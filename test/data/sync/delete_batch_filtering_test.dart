import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/sync/domain/hlc.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/core/sync/domain/version_vector.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/sync/batch_applier.dart';
import 'package:my_sweet_home/data/sync/change_capture.dart';
import 'package:my_sweet_home/data/sync/sync_batch_factory.dart';
import 'package:my_sweet_home/data/sync/sync_table_registry_impl.dart';
import 'package:my_sweet_home/data/sync/tombstones.dart';

import '../../fakes/fake_clock.dart';

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  group('Delete triggers, cascade notify, and tombstone filtering', () {
    late AppDatabase dbA;
    late AppDatabase dbB;
    late FakeClock clock;
    late ChangeCapture captureA;
    late DriftBatchApplier applierB;
    late SyncBatchFactory factoryA;

    const hhId = 'hh-delete-filter';
    const siteA = 'site-a';
    const siteB = 'site-b';

    setUp(() async {
      clock = FakeClock(DateTime.utc(2026, 12, 18, 14, 0));
      dbA = AppDatabase.memory();
      dbB = AppDatabase.memory();
      captureA = ChangeCapture(db: dbA, clock: clock);
      final captureB = ChangeCapture(db: dbB, clock: clock);
      await captureA.activateHousehold(
        householdId: hhId,
        name: 'Home',
        localSiteId: siteA,
      );
      await captureB.activateHousehold(
        householdId: hhId,
        name: 'Home',
        localSiteId: siteB,
      );
      applierB = DriftBatchApplier(
        db: dbB,
        registry: SyncTableRegistryImpl(),
        changeCapture: captureB,
        clock: clock,
      );
      factoryA = SyncBatchFactory(db: dbA, clock: clock);
    });

    tearDown(() async {
      applierB.dispose();
      await dbA.close();
      await dbB.close();
    });

    test(
      'delete trigger writes tombstone, cleans versions, bumps HLC',
      () async {
        await dbA
            .into(dbA.checklistItems)
            .insert(
              ChecklistItemsCompanion.insert(
                id: 'chk-1',
                roomCategory: 'Kitchen',
                title: 'Toaster',
              ),
            );
        final before = await captureA.getCapturedVersions(
          tableName: 'checklist_items',
          rowId: 'chk-1',
        );
        final maxInsert = before
            .map((v) => v.hlc)
            .reduce((a, b) => a > b ? a : b);

        await (dbA.delete(
          dbA.checklistItems,
        )..where((t) => t.id.equals('chk-1'))).go();
        expect(
          await captureA.getCapturedVersions(
            tableName: 'checklist_items',
            rowId: 'chk-1',
          ),
          isEmpty,
        );
        final tombs = await captureA.getCapturedTombstones(
          tableName: 'checklist_items',
          rowId: 'chk-1',
        );
        expect(tombs, hasLength(1));
        expect(tombs.first.hlc > maxInsert, isTrue);
        expect(
          (await captureA.getMaxRecordedHlc(siteA))! >= tombs.first.hlc,
          isTrue,
        );
      },
    );

    test(
      'BatchApplier notifies cascade-deleted child streams on purge',
      () async {
        await dbA
            .into(dbA.shoppingLists)
            .insert(ShoppingListsCompanion.insert(id: 'lp', name: 'Party'));
        await dbA
            .into(dbA.shoppingItems)
            .insert(
              ShoppingItemsCompanion.insert(
                id: 'ip1',
                listId: const Value('lp'),
                freeText: const Value('Soda'),
                position: 0,
                source: 'manual',
              ),
            );
        final initBatch = (await factoryA.forRecipient(null)).valueOrNull!;
        expect((await applierB.apply(initBatch)).isOk, isTrue);

        final itemCounts = <int>[];
        final sub = dbB
            .select(dbB.shoppingItems)
            .watch()
            .listen((r) => itemCounts.add(r.length));
        addTearDown(sub.cancel);
        await pumpEventQueue();
        expect(itemCounts.last, 1);

        final purgeHlc = Hlc(
          millis: clock.nowUtc().millisecondsSinceEpoch + 5000,
          counter: 0,
          siteId: siteA,
        );
        await applierB.apply(
          SyncBatch(
            householdId: hhId,
            fromSiteId: siteA,
            senderVector: VersionVector({siteA: purgeHlc}),
            purged: [
              RowTombstone(
                id: 't-lp',
                table: 'shopping_lists',
                rowId: 'lp',
                hlc: purgeHlc,
                purgedAt: clock.nowUtc().toIso8601String(),
              ),
            ],
          ),
        );
        await pumpEventQueue();
        expect(itemCounts.last, 0);
      },
    );

    test(
      'SyncBatchFactory filters tombstones by area, rule, and ack',
      () async {
        await captureA.activateHousehold(
          householdId: hhId,
          name: 'Home Only',
          localSiteId: siteA,
          sharedAreas: [SyncArea.home, SyncArea.catalog],
        );
        final h1 = Hlc(millis: 1000, counter: 0, siteId: siteA);
        final h2 = Hlc(millis: 2000, counter: 0, siteId: siteA);
        final h3 = Hlc(millis: 3000, counter: 0, siteId: siteA);
        final store = TombstoneStore(db: dbA, clock: clock);
        await store.recordPurge(table: 'shopping_items', rowId: 's1', hlc: h1);
        await store.recordPurge(table: 'expenses', rowId: 'e1', hlc: h2);
        await store.recordPurge(table: 'recurring_rules', rowId: 'r1', hlc: h3);

        final all = (await factoryA.forRecipient(null)).valueOrNull!;
        expect(all.purged.map((t) => t.rowId).toSet(), {'s1', 'r1'});
        final delta = (await factoryA.forRecipient(VersionVector({siteA: h1})))
            .valueOrNull!;
        expect(delta.purged.map((t) => t.rowId).toSet(), {'r1'});
      },
    );
  });
}

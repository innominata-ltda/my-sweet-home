import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/sync/domain/column_version.dart';
import 'package:my_sweet_home/core/sync/domain/hlc.dart';
import 'package:my_sweet_home/core/sync/domain/sync_applied_event.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/core/sync/domain/version_vector.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/sync/batch_applier.dart';
import 'package:my_sweet_home/data/sync/change_capture.dart';
import 'package:my_sweet_home/data/sync/sync_batch_factory.dart';
import 'package:my_sweet_home/data/sync/sync_table_registry_impl.dart';
import 'package:my_sweet_home/features/sync/data/household_sync_coordinator.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';

import '../../fakes/fake_clock.dart';
import 'delete_replication_harness.dart';

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  test('BatchApplier refreshes watch streams, suppresses echo, and blocks resurrection', () async {
    final clock = FakeClock(DateTime.utc(2026, 12, 18, 14, 0));
    final dbA = AppDatabase.memory();
    final dbB = AppDatabase.memory();
    final captureA = ChangeCapture(db: dbA, clock: clock);
    final captureB = ChangeCapture(db: dbB, clock: clock);
    const hhId = 'hh-delete-test';
    const siteA = 'site-a';
    const siteB = 'site-b';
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
    final applierB = DriftBatchApplier(
      db: dbB,
      registry: SyncTableRegistryImpl(),
      changeCapture: captureB,
      clock: clock,
    );
    final factoryA = SyncBatchFactory(db: dbA, clock: clock);
    addTearDown(() async {
      applierB.dispose();
      await dbA.close();
      await dbB.close();
    });

    await dbA
        .into(dbA.shoppingLists)
        .insert(ShoppingListsCompanion.insert(id: 'l1', name: 'Groceries'));
    await dbA
        .into(dbA.shoppingItems)
        .insert(
          ShoppingItemsCompanion.insert(
            id: 'i1',
            listId: const Value('l1'),
            freeText: const Value('Bread'),
            position: 0,
            source: 'manual',
          ),
        );
    final initBatch = (await factoryA.forRecipient(null)).valueOrNull!;
    expect((await applierB.apply(initBatch)).isOk, isTrue);
    await pumpEventQueue();

    final counts = <int>[];
    final events = <SyncAppliedEvent>[];
    final watchSub = dbB
        .select(dbB.shoppingItems)
        .watch()
        .listen((r) => counts.add(r.length));
    final eventSub = applierB.onBatchApplied.listen(events.add);
    var syncCalls = 0;
    final coordinator = HouseholdSyncCoordinator.fromDatabase(
      householdStream: Stream.value(
        Household(
          id: hhId,
          name: 'Home',
          localSiteId: siteB,
          sharedAreas: const {SyncArea.home, SyncArea.catalog},
          createdAt: clock.nowUtc(),
          joinedAt: clock.nowUtc(),
        ),
      ),
      lanTransport: NoopSyncTransport(),
      syncRunner: () async {
        syncCalls++;
        return const Ok(SyncReport());
      },
      database: dbB,
      onBatchApplied: applierB.onBatchApplied,
      clock: clock,
      debounceDuration: const Duration(milliseconds: 30),
    )..start();
    addTearDown(() async {
      await watchSub.cancel();
      await eventSub.cancel();
      await coordinator.dispose();
    });
    await pumpEventQueue();
    expect(counts.last, 1);

    await (dbA.delete(dbA.shoppingItems)..where((t) => t.id.equals('i1'))).go();
    final delBatch = (await factoryA.forRecipient(initBatch.senderVector))
        .valueOrNull!;
    expect(
      (await applierB.apply(delBatch)).valueOrNull!.appliedTombstonesCount,
      1,
    );
    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(counts.last, 0);
    expect(syncCalls, 0);
    expect(events.single.changesAppliedCount, 1);
    final tombsB = await captureB.getCapturedTombstones();
    expect(tombsB.single.hlc.siteId, siteA);

    final futureHlc = Hlc(
      millis: clock.nowUtc().millisecondsSinceEpoch + 60000,
      counter: 0,
      siteId: siteA,
    );
    final res = await applierB.apply(
      SyncBatch(
        householdId: hhId,
        fromSiteId: siteA,
        senderVector: VersionVector({siteA: futureHlc}),
        changes: [
          ColumnVersion(
            table: 'shopping_items',
            rowId: 'i1',
            column: 'free_text',
            value: 'Zombie',
            hlc: futureHlc,
          ),
        ],
      ),
    );
    expect(res.valueOrNull!.appliedChangesCount, 0);
    expect(await dbB.select(dbB.shoppingItems).get(), isEmpty);
  });
}

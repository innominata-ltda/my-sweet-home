import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/features/extras/data/drift_stock_repository.dart';
import 'package:my_sweet_home/features/extras/data/repositories/drift_checklist_repository.dart';
import 'package:my_sweet_home/features/shopping/data/drift_shopping_list_repository.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_item.dart'
    as shop_domain;
import 'package:my_sweet_home/features/shopping/domain/models/shopping_list.dart'
    as shop_domain;
import 'package:my_sweet_home/features/shopping/domain/services/shopping_item_parser.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';
import 'package:my_sweet_home/features/sync/domain/sync_batch.dart';

import '../../fakes/fake_clock.dart';
import 'delete_replication_harness.dart';

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  test(
    'shopping, checklist, and stock hard deletes replicate over LAN',
    () async {
      final key = HouseholdKey(List.generate(32, (i) => i ^ 0x5A));
      final clock = FakeClock(DateTime.utc(2026, 12, 18, 15, 0));
      final nodeA = await createDeleteTestNode(
        key: key,
        clock: clock,
        sitePrefix: 'site-a',
      );
      final hhA = (await nodeA.repo.getHousehold()).valueOrNull!;
      final nodeB = await createDeleteTestNode(
        key: key,
        clock: clock,
        sitePrefix: 'site-b',
        existingHouseholdId: hhA.id,
        existingHouseholdName: hhA.name,
      );
      addTearDown(nodeA.dispose);
      addTearDown(nodeB.dispose);

      await seedDeleteTestCatalog(nodeA.db);
      await seedDeleteTestCatalog(nodeB.db);
      await Future.wait([nodeA.transport.start(), nodeB.transport.start()]);
      final hhB = (await nodeB.repo.getHousehold()).valueOrNull!;
      nodeA.transport.registerPeer(
        DiscoveredPeer(
          siteId: hhB.localSiteId,
          address: '127.0.0.1',
          port: nodeB.transport.serverPort!,
        ),
      );

      final shopA = DriftShoppingListRepository(
        nodeA.db,
        const DefaultShoppingItemParser(),
        clock,
      );
      final chkA = DriftChecklistRepository(
        db: nodeA.db,
        clock: clock,
        idGenerator: nodeA.idGen,
      );
      final stockA = DriftStockRepository(nodeA.db, nodeA.idGen, clock);

      await shopA.save(
        shop_domain.ShoppingList(
          id: 'sl-1',
          name: 'Market',
          createdAt: clock.nowUtc(),
          items: const [
            shop_domain.ShoppingItem(
              id: 'si-1',
              rawText: 'Coffee',
              parsedName: 'Coffee',
            ),
            shop_domain.ShoppingItem(
              id: 'si-2',
              rawText: 'Sugar',
              parsedName: 'Sugar',
            ),
          ],
        ),
      );
      await nodeA.db
          .into(nodeA.db.checklistItems)
          .insert(
            ChecklistItemsCompanion.insert(
              id: 'chk-1',
              roomCategory: 'Kitchen',
              title: 'Pan',
            ),
          );
      await stockA.upsertStockItem(
        id: 'st-1',
        productId: 'prod-milk',
        quantity: const Quantity(2000, Unit.l),
      );
      expect(
        (await nodeA.transport.syncNow()).valueOrNull!.sentChangesCount,
        greaterThan(0),
      );

      final shopC = <int>[];
      final chkC = <int>[];
      final stC = <int>[];
      final subs = [
        nodeB.db
            .select(nodeB.db.shoppingItems)
            .watch()
            .listen((r) => shopC.add(r.length)),
        nodeB.db
            .select(nodeB.db.checklistItems)
            .watch()
            .listen((r) => chkC.add(r.length)),
        nodeB.db
            .select(nodeB.db.stockItems)
            .watch()
            .listen((r) => stC.add(r.length)),
      ];
      addTearDown(() async {
        for (final s in subs) {
          await s.cancel();
        }
      });
      await pumpEventQueue();
      expect([shopC.last, chkC.last, stC.last], [2, 1, 1]);

      await shopA.save(
        shop_domain.ShoppingList(
          id: 'sl-1',
          name: 'Market',
          createdAt: clock.nowUtc(),
          items: const [
            shop_domain.ShoppingItem(
              id: 'si-2',
              rawText: 'Sugar',
              parsedName: 'Sugar',
            ),
          ],
        ),
      );
      expect((await chkA.deleteItem('chk-1')).isOk, isTrue);
      expect((await stockA.deleteStockItem('st-1')).isOk, isTrue);

      final delSync = await nodeA.transport.syncNow();
      expect(delSync.valueOrNull!.sentChangesCount, greaterThan(0));
      await pumpEventQueue();
      expect([shopC.last, chkC.last, stC.last], [1, 0, 0]);
      final tombsB = await nodeB.capture.getCapturedTombstones();
      expect(tombsB.every((t) => t.hlc.siteId == hhA.localSiteId), isTrue);
      expect(
        (await nodeA.transport.syncNow()).valueOrNull!.sentChangesCount,
        0,
      );
    },
  );
}

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/recurrence/recurrence_rule.dart';
import 'package:my_sweet_home/features/bills/data/repositories/drift_bill_payment_repository.dart';
import 'package:my_sweet_home/features/bills/data/repositories/drift_bill_repository.dart';
import 'package:my_sweet_home/features/bills/domain/bill.dart' as bill_domain;
import 'package:my_sweet_home/features/bills/domain/bill_payment.dart'
    as bill_domain;
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';
import 'package:my_sweet_home/features/recipes/data/repositories/drift_recipe_repository.dart';
import 'package:my_sweet_home/features/recipes/domain/models/ingredient.dart';
import 'package:my_sweet_home/features/recipes/domain/models/recipe.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';
import 'package:my_sweet_home/features/sync/domain/sync_batch.dart';

import '../../fakes/fake_clock.dart';
import 'delete_replication_harness.dart';

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  test(
    'bill and recipe updates, cascades, and deletes replicate over LAN',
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

      final billA = DriftBillRepository(nodeA.db, idGenerator: nodeA.idGen);
      final payA = DriftBillPaymentRepository(nodeA.db);
      final recA = DriftRecipeRepository(nodeA.db, clock);

      final bill = (await billA.upsert(
        bill_domain.NewBill(
          id: 'bill-1',
          title: 'Internet',
          categoryId: const CategoryId('cat-general'),
          dueDay: 10,
          recurrence: RecurrenceRule.tryParse('FREQ=MONTHLY;INTERVAL=1')!,
          amount: const Money(12000),
          isEstimated: false,
        ),
      )).valueOrNull!;
      await payA.upsertOccurrences([
        bill_domain.BillPayment(
          id: 'pay-1',
          billId: bill.id,
          dueOn: DateTime.utc(2026, 12, 10),
        ),
      ]);
      await recA.upsert(
        const NewRecipe(
          id: 'rec-1',
          title: 'Cake',
          ingredients: [Ingredient(name: 'Flour')],
          prepText: 'Bake',
          timeMinutes: 30,
          servings: 6,
          tags: {'sweet', 'party'},
        ),
      );
      expect(
        (await nodeA.transport.syncNow()).valueOrNull!.sentChangesCount,
        greaterThan(0),
      );

      final billC = <int>[];
      final recC = <int>[];
      final subs = [
        nodeB.db
            .select(nodeB.db.bills)
            .watch()
            .listen((r) => billC.add(r.length)),
        nodeB.db
            .select(nodeB.db.recipes)
            .watch()
            .listen((r) => recC.add(r.length)),
      ];
      addTearDown(() async {
        for (final s in subs) {
          await s.cancel();
        }
      });
      await pumpEventQueue();
      expect([billC.last, recC.last], [1, 1]);

      expect(
        (await billA.upsert(
          bill_domain.NewBill(
            id: bill.id,
            title: 'Fiber',
            categoryId: const CategoryId('cat-general'),
            dueDay: 12,
            recurrence: RecurrenceRule.tryParse('FREQ=MONTHLY;INTERVAL=1')!,
            amount: const Money(13500),
            isEstimated: false,
          ),
        )).isOk,
        isTrue,
      );
      expect(
        (await recA.upsert(
          const NewRecipe(
            id: 'rec-1',
            title: 'Choc Cake',
            ingredients: [Ingredient(name: 'Cocoa')],
            prepText: 'Bake',
            timeMinutes: 35,
            servings: 8,
            tags: {'sweet'},
          ),
        )).isOk,
        isTrue,
      );
      expect(
        await nodeA.tombstones.getTombstone('recipe_tags', 'rec-1:sweet'),
        isNull,
      );
      expect(
        await nodeA.tombstones.getTombstone('recipe_tags', 'rec-1:party'),
        isNotNull,
      );

      expect((await billA.delete('bill-1')).isOk, isTrue);
      expect((await recA.remove('rec-1')).isOk, isTrue);
      final delSync = await nodeA.transport.syncNow();
      expect(delSync.valueOrNull!.sentChangesCount, greaterThan(0));
      await pumpEventQueue();

      expect([billC.last, recC.last], [0, 0]);
      expect(await nodeB.db.select(nodeB.db.billPayments).get(), isEmpty);
      expect(await nodeB.db.select(nodeB.db.recipeTags).get(), isEmpty);
      expect(await nodeB.db.select(nodeB.db.recipeIngredients).get(), isEmpty);
      final tombsB = await nodeB.capture.getCapturedTombstones();
      expect(tombsB.every((t) => t.hlc.siteId == hhA.localSiteId), isTrue);
    },
  );
}

import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/data/database/database.dart'
    hide ShoppingItem, ShoppingList;
import 'package:my_sweet_home/features/shopping/data/drift_shopping_list_repository.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_item.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_list.dart';
import 'package:my_sweet_home/features/shopping/domain/services/shopping_item_parser.dart';

import '../../../fakes/fake_clock.dart';

void main() {
  group('DriftShoppingListRepository granular mutations (sync-safe)', () {
    late AppDatabase db;
    late DriftShoppingListRepository repo;
    final now = DateTime.utc(2026, 12, 20, 12);

    setUp(() async {
      db = AppDatabase.memory();
      repo = DriftShoppingListRepository(
        db,
        const DefaultShoppingItemParser(),
        FakeClock(now),
      );
      await db
          .into(db.syncHouseholds)
          .insert(
            SyncHouseholdsCompanion.insert(
              id: 'h1',
              name: 'Home',
              localSiteId: 'site-a',
              sharedAreas: 'shopping,catalog',
              createdAt: now.toIso8601String(),
              joinedAt: now.toIso8601String(),
              active: const Value(true),
            ),
          );
      await repo.save(
        ShoppingList(
          id: 'default',
          name: 'Market',
          createdAt: now,
          items: const [
            ShoppingItem(id: 'i1', rawText: 'Milk', parsedName: 'Milk'),
          ],
        ),
      );
    });

    tearDown(() => db.close());

    Future<List<String>> tombstonedItemIds() async {
      final rows = await db
          .customSelect(
            "SELECT row_id FROM sync_row_tombstones WHERE table_name = 'shopping_items';",
          )
          .get();
      return rows.map((r) => r.read<String>('row_id')).toList();
    }

    test(
      'upsertItem preserves concurrent item Y with zero tombstones',
      () async {
        await db
            .into(db.shoppingItems)
            .insert(
              ShoppingItemsCompanion.insert(
                id: 'i-remote',
                listId: const Value('default'),
                freeText: const Value('Eggs'),
                source: 'manual',
                position: 1,
              ),
            );

        final res = await repo.upsertItem(
          'default',
          const ShoppingItem(
            id: 'i-local',
            rawText: 'Bread',
            parsedName: 'Bread',
          ),
        );
        expect(res.isOk, isTrue);

        final list = (await repo.getById('default')).valueOrNull!;
        expect(list.items.map((i) => i.id).toSet(), {
          'i1',
          'i-remote',
          'i-local',
        });
        expect(await tombstonedItemIds(), isEmpty);
      },
    );

    test(
      'deleteItems tombstones only target IDs and keeps concurrent items',
      () async {
        await repo.upsertItem(
          'default',
          const ShoppingItem(
            id: 'i-bought',
            rawText: 'Salt',
            parsedName: 'Salt',
          ),
        );
        await repo.upsertItem(
          'default',
          const ShoppingItem(
            id: 'i-remote',
            rawText: 'Eggs',
            parsedName: 'Eggs',
          ),
        );

        expect((await repo.deleteItems('default', const [])).isOk, isTrue);
        expect(await tombstonedItemIds(), isEmpty);

        final res = await repo.deleteItems('default', const ['i-bought']);
        expect(res.isOk, isTrue);

        final list = (await repo.getById('default')).valueOrNull!;
        expect(list.items.map((i) => i.id).toSet(), {'i1', 'i-remote'});
        expect(await tombstonedItemIds(), ['i-bought']);
      },
    );
  });
}

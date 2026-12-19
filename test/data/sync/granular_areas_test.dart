library;

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/core/sync/domain/version_vector.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/sync/sync_batch_factory.dart';
import 'package:my_sweet_home/data/sync/sync_table_registry_impl.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_join_preview_flow.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('SyncTableRegistryImpl granular areas', () {
    final registry = SyncTableRegistryImpl();

    test('expandLegacyAreas expands home and finance to granular domains', () {
      expect(
        SyncTableRegistryImpl.expandLegacyAreas({SyncArea.home}),
        equals(SyncArea.homeDomains),
      );
      expect(
        SyncTableRegistryImpl.expandLegacyAreas({SyncArea.finance}),
        equals(SyncArea.financeDomains),
      );
      expect(
        SyncTableRegistryImpl.expandLegacyAreas({
          SyncArea.catalog,
          SyncArea.home,
          SyncArea.finance,
        }),
        equals({SyncArea.catalog, ...SyncArea.functionalAreas}),
      );
    });

    test('effectiveAreas handles empty, catalog-only, and single domain', () {
      expect(SyncTableRegistryImpl.effectiveAreas({}), isEmpty);
      expect(SyncTableRegistryImpl.effectiveAreas({SyncArea.catalog}), isEmpty);
      expect(
        SyncTableRegistryImpl.effectiveAreas({SyncArea.shopping}),
        equals({SyncArea.shopping, SyncArea.catalog}),
      );
    });

    test('isTableInAreas filters granular tables and derived tables', () {
      expect(
        SyncTableRegistryImpl.isTableInAreas(registry, 'shopping_lists', {
          SyncArea.shopping,
        }),
        isTrue,
      );
      expect(
        SyncTableRegistryImpl.isTableInAreas(registry, 'shopping_lists', {
          SyncArea.tasks,
        }),
        isFalse,
      );
      expect(
        SyncTableRegistryImpl.isTableInAreas(registry, 'bill_payments', {
          SyncArea.bills,
        }),
        isTrue,
      );
      expect(
        SyncTableRegistryImpl.isTableInAreas(registry, 'expenses', {
          SyncArea.bills,
        }),
        isFalse,
      );
      expect(
        SyncTableRegistryImpl.isTableInAreas(registry, 'recurring_rules', {
          SyncArea.shopping,
        }),
        isFalse,
      );
      expect(
        SyncTableRegistryImpl.isTableInAreas(registry, 'recurring_rules', {
          SyncArea.tasks,
        }),
        isTrue,
      );
      expect(
        SyncTableRegistryImpl.isTableInAreas(
          registry,
          'price_points',
          SyncArea.functionalAreas,
        ),
        isFalse,
      );
      expect(
        SyncTableRegistryImpl.isTableInAreas(
          registry,
          'unknown_table',
          SyncArea.functionalAreas,
        ),
        isFalse,
      );
    });

    test('parseInviteSharedAreas expands legacy and granular payloads', () {
      expect(
        parseInviteSharedAreas(['catalog', 'home', 'finance']),
        equals({SyncArea.catalog, ...SyncArea.functionalAreas}),
      );
      expect(
        parseInviteSharedAreas(['shopping', 'bills']),
        equals({SyncArea.catalog, SyncArea.shopping, SyncArea.bills}),
      );
      expect(
        parseInviteSharedAreas(null),
        equals({SyncArea.catalog, ...SyncArea.functionalAreas}),
      );
      expect(
        parseInviteSharedAreas(['catalog']),
        equals({SyncArea.catalog, ...SyncArea.functionalAreas}),
      );
    });
  });

  group('SyncBatchFactory granular filtering', () {
    late AppDatabase db;
    late SyncBatchFactory factory;

    setUp(() {
      db = AppDatabase.memory();
      factory = SyncBatchFactory(db: db);
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'excludes disabled shopping domain while enabled tasks sync',
      () async {
        await db
            .into(db.syncHouseholds)
            .insert(
              SyncHouseholdsCompanion.insert(
                id: 'hh-1',
                name: 'Home',
                localSiteId: 'site-a',
                sharedAreas: 'catalog,tasks',
                createdAt: '2026-12-01T10:00:00.000Z',
                joinedAt: '2026-12-01T10:00:00.000Z',
                active: const Value(true),
              ),
            );

        await db
            .into(db.shoppingLists)
            .insert(
              ShoppingListsCompanion.insert(id: 'list-1', name: 'Groceries'),
            );
        await db
            .into(db.shoppingItems)
            .insert(
              ShoppingItemsCompanion.insert(
                id: 'item-1',
                listId: const Value('list-1'),
                position: 0,
                source: 'manual',
              ),
            );
        await db
            .into(db.tasks)
            .insert(
              TasksCompanion.insert(id: 'task-1', title: 'Vacuum living room'),
            );

        final result = await factory.forRecipient(VersionVector.empty);
        expect(result.isOk, isTrue);
        final tables = result.valueOrNull!.changes.map((c) => c.table).toSet();

        expect(tables, contains('tasks'));
        expect(tables, isNot(contains('shopping_lists')));
        expect(tables, isNot(contains('shopping_items')));
      },
    );

    test('does not expand empty shared_areas into all areas', () async {
      await db
          .into(db.syncHouseholds)
          .insert(
            SyncHouseholdsCompanion.insert(
              id: 'hh-empty',
              name: 'Empty',
              localSiteId: 'site-a',
              sharedAreas: '',
              createdAt: '2026-12-01T10:00:00.000Z',
              joinedAt: '2026-12-01T10:00:00.000Z',
              active: const Value(true),
            ),
          );

      await db
          .into(db.tasks)
          .insert(
            TasksCompanion.insert(id: 'task-hidden', title: 'Private task'),
          );

      final result = await factory.forRecipient(VersionVector.empty);
      expect(result.isOk, isTrue);
      expect(result.valueOrNull!.changes, isEmpty);
    });
  });
}

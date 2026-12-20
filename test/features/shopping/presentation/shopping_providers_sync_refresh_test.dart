import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/sync/domain/sync_applied_event.dart';
import 'package:my_sweet_home/features/prices/data/prices_repository_provider.dart';
import 'package:my_sweet_home/features/prices/domain/price_point/price_point.dart';
import 'package:my_sweet_home/features/prices/domain/price_point/price_point_repository.dart';
import 'package:my_sweet_home/features/prices/domain/price_point/price_stats.dart';
import 'package:my_sweet_home/features/prices/domain/price_point/store_ranking.dart';
import 'package:my_sweet_home/features/shopping/data/shopping_repository_provider.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_item.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_list.dart';
import 'package:my_sweet_home/features/shopping/domain/repositories/shopping_list_repository.dart';
import 'package:my_sweet_home/features/shopping/presentation/providers/shopping_providers.dart';
import 'package:my_sweet_home/features/sync/data/household_repository_provider.dart';

class _FakeShoppingRepo implements ShoppingListRepository {
  _FakeShoppingRepo(this.lists);
  List<ShoppingList> lists;
  int getByIdCalls = 0;
  int getAllCalls = 0;

  @override
  Future<Result<List<ShoppingList>, Failure>> getAll() async {
    getAllCalls++;
    return Ok(List.of(lists));
  }

  @override
  Future<Result<ShoppingList, Failure>> getById(String id) async {
    getByIdCalls++;
    final match = lists.where((l) => l.id == id);
    if (match.isEmpty) return const Err(NotFoundFailure(what: 'list'));
    return Ok(match.first);
  }

  @override
  Future<Result<void, Failure>> save(ShoppingList list) async {
    lists = [for (final l in lists) l.id == list.id ? list : l];
    return const Ok(null);
  }
}

class _FakePriceRepo implements PricePointRepository {
  @override
  Future<Result<void, Failure>> saveAll(
    List<PricePoint> points, {
    String? purchaseId,
  }) async => const Ok(null);
  @override
  Future<Result<List<PricePoint>, Failure>> getByProduct(
    String productId, {
    required DateTime since,
    String? storeId,
  }) async => const Ok([]);
  @override
  Future<Result<PriceStats, Failure>> getStatsByProduct(
    String productId, {
    required DateTime since,
    required int windowDays,
  }) async => const Err(NotFoundFailure(what: 'stats'));
  @override
  Future<Result<List<StoreRanking>, Failure>> getCheapestStores(
    String productId, {
    required DateTime since,
    int windowDays = 30,
    int minObservations = 2,
  }) async => const Ok([]);
}

SyncAppliedEvent _evt(String table, String row) => SyncAppliedEvent(
  householdId: 'h1',
  fromSiteId: 'peer',
  touchedTables: {table},
  touchedRowIds: {row},
  changesAppliedCount: 1,
);

void main() {
  group('Shopping providers reactive sync refresh', () {
    late StreamController<SyncAppliedEvent> events;
    late _FakeShoppingRepo repo;
    late ProviderContainer container;
    final baseList = ShoppingList(
      id: 'default',
      name: 'Market',
      createdAt: DateTime.utc(2026, 12, 20),
      items: const [
        ShoppingItem(id: 'i1', rawText: 'Milk', parsedName: 'Milk'),
      ],
    );

    setUp(() {
      events = StreamController<SyncAppliedEvent>.broadcast();
      repo = _FakeShoppingRepo([baseList]);
      container = ProviderContainer(
        overrides: [
          shoppingListRepositoryProvider.overrideWithValue(repo),
          pricePointRepositoryProvider.overrideWithValue(_FakePriceRepo()),
          syncAppliedEventsStreamProvider.overrideWith((_) => events.stream),
        ],
      );
    });

    tearDown(() async {
      container.dispose();
      await events.close();
    });

    test('reloads silently on shopping_items event, ignores others', () async {
      final sub = container.listen(
        shoppingListDetailProvider('default'),
        (_, _) {},
      );
      final notifier = sub.read();
      await pumpEventQueue();
      expect(notifier.state.list?.items.length, 1);
      final initialCalls = repo.getByIdCalls;
      events.add(_evt('tasks', 't1'));
      await pumpEventQueue();
      expect(repo.getByIdCalls, initialCalls);
      repo.lists = [
        baseList.copyWith(
          items: [
            ...baseList.items,
            const ShoppingItem(id: 'i2', rawText: 'Bread', parsedName: 'Bread'),
          ],
        ),
      ];
      events.add(_evt('shopping_items', 'i2'));
      await pumpEventQueue();
      expect(repo.getByIdCalls, initialCalls + 1);
      expect(notifier.state.list?.items.length, 2);
      expect(notifier.state.isLoading, isFalse);
      sub.close();
    });

    test(
      'invalidates allShoppingListsProvider on shopping_lists event',
      () async {
        final sub = container.listen(allShoppingListsProvider, (_, _) {});
        expect(
          (await container.read(allShoppingListsProvider.future)).length,
          1,
        );
        final initialCalls = repo.getAllCalls;
        repo.lists = [
          baseList,
          ShoppingList(
            id: 'l2',
            name: 'Pharmacy',
            createdAt: DateTime.utc(2026, 12, 20),
          ),
        ];
        events.add(_evt('shopping_lists', 'l2'));
        await pumpEventQueue();
        expect(
          (await container.read(allShoppingListsProvider.future)).length,
          2,
        );
        expect(repo.getAllCalls, greaterThan(initialCalls));
        sub.close();
      },
    );

    test('does not reload after disposal', () async {
      final sub = container.listen(
        shoppingListDetailProvider('default'),
        (_, _) {},
      );
      await pumpEventQueue();
      final callsBeforeDispose = repo.getByIdCalls;
      sub.close();
      container.dispose();
      events.add(_evt('shopping_items', 'i2'));
      await pumpEventQueue();
      expect(repo.getByIdCalls, callsBeforeDispose);
      container = ProviderContainer();
    });
  });
}

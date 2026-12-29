import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/prices/data/prices_repository_provider.dart';
import 'package:my_sweet_home/features/prices/domain/price_point/price_point.dart';
import 'package:my_sweet_home/features/prices/domain/price_point/price_point_repository.dart';
import 'package:my_sweet_home/features/prices/domain/price_point/price_stats.dart';
import 'package:my_sweet_home/features/prices/domain/price_point/store_ranking.dart';
import 'package:my_sweet_home/features/shopping/data/shopping_repository_provider.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_item.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_list.dart';
import 'package:my_sweet_home/features/shopping/domain/repositories/shopping_list_repository.dart';
import 'package:my_sweet_home/features/shopping/presentation/shopping_list_screen.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/sequential_id_generator.dart';

class _FakeShoppingRepo implements ShoppingListRepository {
  _FakeShoppingRepo(this.list);
  ShoppingList list;

  @override
  Future<Result<List<ShoppingList>, Failure>> getAll() async => Ok([list]);

  @override
  Future<Result<ShoppingList, Failure>> getById(String id) async => Ok(list);

  @override
  Future<Result<void, Failure>> save(ShoppingList updated) async {
    list = updated;
    return const Ok(null);
  }
}

class _FakePriceRepo implements PricePointRepository {
  @override
  Future<Result<List<PricePoint>, Failure>> getByProduct(
    String productId, {
    required DateTime since,
    String? storeId,
  }) async => const Ok([]);

  @override
  Future<Result<List<StoreRanking>, Failure>> getCheapestStores(
    String productId, {
    required DateTime since,
    int windowDays = 30,
    int minObservations = 2,
  }) async => const Ok([]);

  @override
  Future<Result<PriceStats, Failure>> getStatsByProduct(
    String productId, {
    required DateTime since,
    required int windowDays,
  }) async => const Ok(
    PriceStats(averagePrice: Money(1000), observationsCount: 1, windowDays: 30),
  );

  @override
  Future<Result<void, Failure>> saveAll(
    List<PricePoint> points, {
    String? purchaseId,
  }) async => const Ok(null);
}

void main() {
  testWidgets('Market Mode toggles grouping, Other fallback, and shortcuts', (
    tester,
  ) async {
    final list = ShoppingList(
      id: 'default',
      name: 'Groceries',
      createdAt: DateTime.utc(2026, 12, 28),
      items: const [
        ShoppingItem(
          id: 'i1',
          rawText: '1 Milk',
          parsedName: 'Milk',
          parsedQuantity: Quantity(1000, Unit.l),
          productId: 'p-milk',
        ),
        ShoppingItem(
          id: 'i2',
          rawText: '1 Apples',
          parsedName: 'Apples',
          parsedQuantity: Quantity(1000, Unit.kg),
          productId: 'p-apple',
        ),
        ShoppingItem(
          id: 'i3',
          rawText: '1 Batteries',
          parsedName: 'Batteries',
          parsedQuantity: Quantity(1000, Unit.un),
        ),
      ],
    );
    final shoppingRepo = _FakeShoppingRepo(list);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          shoppingListRepositoryProvider.overrideWithValue(shoppingRepo),
          pricePointRepositoryProvider.overrideWithValue(_FakePriceRepo()),
          clockProvider.overrideWithValue(FakeClock(DateTime.utc(2026, 12))),
          idGeneratorProvider.overrideWithValue(SequentialIdGenerator()),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale('en'),
          home: ShoppingListScreen(
            listId: 'default',
            productCategoryById: {'p-milk': 'dairy', 'p-apple': 'produce'},
            categoryLabelById: {'dairy': 'Dairy', 'produce': 'Produce'},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('shortcut_purchases')), findsOneWidget);
    expect(find.byKey(const Key('market_group_dairy')), findsNothing);

    await tester.tap(find.byKey(const Key('shopping_market_mode_toggle')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('shortcut_purchases')), findsNothing);
    expect(find.byKey(const Key('market_group_dairy')), findsOneWidget);
    expect(find.text('Dairy (1)'), findsOneWidget);
    expect(find.text('Produce (1)'), findsOneWidget);
    expect(find.text('Other (1)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('shopping_market_mode_toggle')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('shortcut_purchases')), findsOneWidget);
    expect(find.byKey(const Key('market_group_dairy')), findsNothing);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/prices/domain/usecases/compare_packages_usecase.dart';
import 'package:my_sweet_home/features/recipes/domain/models/ingredient.dart';
import 'package:my_sweet_home/features/recipes/domain/models/recipe.dart';
import 'package:my_sweet_home/features/recipes/domain/services/ingredient_scaler.dart';
import 'package:my_sweet_home/features/recipes/domain/usecases/send_ingredients_to_shopping_list_usecase.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_item.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_list.dart';
import 'package:my_sweet_home/features/shopping/domain/repositories/shopping_list_repository.dart';
import 'package:my_sweet_home/features/stock/domain/sync_purchase_to_stock_usecase.dart';

import '../../fakes/fake_stock_repository.dart';
import '../../fakes/sequential_id_generator.dart';

class _InMemoryShoppingRepo implements ShoppingListRepository {
  _InMemoryShoppingRepo(this.list);
  ShoppingList list;

  @override
  Future<Result<ShoppingList, Failure>> getById(String id) async => Ok(list);

  @override
  Future<Result<void, Failure>> save(ShoppingList updated) async {
    list = updated;
    return const Ok(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'ComparePackagesUseCase rounds normalized price instead of truncating',
    () {
      const useCase = ComparePackagesUseCase();
      final res = useCase([
        const PackageInput(
          id: 'A',
          price: Money(1000),
          quantity: Quantity(3000, Unit.un),
        ),
      ]);
      expect(res.isOk, isTrue);
      // 1000 / 3 = 333.333... -> rounds to 333
      expect(res.valueOrNull!.first.normalizedPrice.cents, 333);

      final res2 = useCase([
        const PackageInput(
          id: 'B',
          price: Money(2000),
          quantity: Quantity(3000, Unit.un),
        ),
      ]);
      // 2000 / 3 = 666.666... -> rounds to 667 (not truncated to 666)
      expect(res2.valueOrNull!.first.normalizedPrice.cents, 667);
    },
  );

  test('StandardIngredientScaler rounds instead of truncating', () {
    const scaler = StandardIngredientScaler();
    final out = scaler.scale(
      const [Ingredient(name: 'Flour', quantity: Quantity(2000, Unit.g))],
      from: 3,
      to: 1,
    );
    expect(out.first.exact!.valueMilli, 667);
  });

  test(
    'SyncPurchaseToStockUseCase converts same-dimension units (g + kg)',
    () async {
      final stockRepo = FakeStockRepository();
      final useCase = SyncPurchaseToStockUseCase(stockRepo);
      final report = await useCase(const [
        PurchasedStockDelta(
          productId: 'rice',
          quantity: Quantity(1000, Unit.kg),
        ),
        PurchasedStockDelta(
          productId: 'rice',
          quantity: Quantity(500000, Unit.g),
        ),
      ], restockedAtUtc: DateTime.utc(2026, 5, 1));
      expect(report.updatedCount, 1);
      expect(report.skippedMismatches, 0);
      final saved = (await stockRepo.getStockItemByProductId('rice'))
          .valueOrNull!;
      expect(saved.quantity.unit, Unit.kg);
      expect(saved.quantity.valueMilli, 1500);
    },
  );

  test('SendIngredientsToShoppingListUseCase rejects incompatible units and clears boughtAt', () async {
    final t0 = DateTime.utc(2026, 5, 1);
    final repo = _InMemoryShoppingRepo(
      ShoppingList(
        id: 'l1',
        name: 'Groceries',
        createdAt: t0,
        items: [
          ShoppingItem(
            id: 'i1',
            rawText: '500 g Sugar',
            parsedName: 'Sugar',
            parsedQuantity: const Quantity(500000, Unit.g),
            boughtAt: t0,
          ),
        ],
      ),
    );
    final useCase = SendIngredientsToShoppingListUseCase(
      repo,
      SequentialIdGenerator(),
    );

    final incompatible = await useCase(
      listId: 'l1',
      targetServings: 2,
      recipe: const Recipe(
        id: 'r1',
        title: 'Syrup',
        servings: 2,
        timeMinutes: 10,
        prepText: 'Boil',
        ingredients: [
          Ingredient(name: 'Sugar', quantity: Quantity(200000, Unit.ml)),
        ],
      ),
    );
    expect(incompatible.isErr, isTrue);
    expect(incompatible.failureOrNull, isA<ValidationFailure>());

    final compatible = await useCase(
      listId: 'l1',
      targetServings: 2,
      recipe: const Recipe(
        id: 'r1',
        title: 'Cake',
        servings: 2,
        timeMinutes: 30,
        prepText: 'Bake',
        ingredients: [
          Ingredient(name: 'Sugar', quantity: Quantity(250000, Unit.g)),
        ],
      ),
    );
    expect(compatible.isOk, isTrue);
    final item = compatible.valueOrNull!.items.first;
    expect(item.boughtAt, isNull);
    expect(item.parsedQuantity!.valueMilli, 750000);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/features/extras/domain/stock_item.dart';
import 'package:my_sweet_home/features/recipes/domain/models/ingredient.dart';
import 'package:my_sweet_home/features/recipes/domain/usecases/recipe_stock_matcher.dart';

void main() {
  test('matches by productId and normalized name with unit conversion', () {
    final matches = RecipeStockMatcher.matchAll(
      ingredients: const [
        Ingredient(
          name: 'Flour',
          productId: 'p-flour',
          quantity: Quantity(500, Unit.g),
        ),
        Ingredient(
          name: 'Feijao',
          quantity: Quantity(2000, Unit.g),
        ),
        Ingredient(
          name: 'Olive Oil',
          quantity: Quantity(100, Unit.ml),
        ),
        Ingredient(
          name: 'Egg',
          productId: 'p-egg',
          quantity: Quantity(2, Unit.un),
        ),
      ],
      stockItems: const [
        StockItem(
          id: 's1',
          productId: 'p-flour',
          quantity: Quantity(1, Unit.kg),
        ),
        StockItem(
          id: 's2',
          productId: 'p-beans',
          quantity: Quantity(1000, Unit.g),
        ),
        StockItem(
          id: 's3',
          productId: 'p-egg',
          quantity: Quantity(500, Unit.g),
        ),
      ],
      productNamesById: const {'p-beans': 'Feijão'},
    );

    expect(matches[0].status, IngredientStockStatus.available);
    expect(matches[1].status, IngredientStockStatus.insufficient);
    expect(matches[2].status, IngredientStockStatus.missing);
    expect(matches[3].status, IngredientStockStatus.unknown);

    expect(RecipeStockMatcher.isReadyToCook(matches), isFalse);
    final missing = RecipeStockMatcher.missingIngredients(matches);
    expect(missing.map((e) => e.name), ['Feijao', 'Olive Oil', 'Egg']);
  });

  test('isReadyToCook returns true when every ingredient is available', () {
    final matches = RecipeStockMatcher.matchAll(
      ingredients: const [
        Ingredient(name: 'Salt', productId: 'p-salt'),
      ],
      stockItems: const [
        StockItem(
          id: 's1',
          productId: 'p-salt',
          quantity: Quantity(1000, Unit.un),
        ),
      ],
    );
    expect(RecipeStockMatcher.isReadyToCook(matches), isTrue);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/features/shopping/domain/models/known_price.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_item.dart';
import 'package:my_sweet_home/features/shopping/domain/services/estimate_policy.dart';
import 'package:my_sweet_home/features/shopping/domain/shopping_category_grouping.dart';

void main() {
  test('groupShoppingItemsByCategory merges unknown category IDs into single Other', () {
    final items = [
      const ShoppingItem(
        id: '1',
        rawText: 'Mystery A',
        parsedName: 'Mystery A',
        productId: 'p1',
      ),
      const ShoppingItem(
        id: '2',
        rawText: 'Mystery B',
        parsedName: 'Mystery B',
        productId: 'p2',
      ),
      const ShoppingItem(
        id: '3',
        rawText: 'Apple',
        parsedName: 'Apple',
        productId: 'p3',
      ),
    ];
    final groups = groupShoppingItemsByCategory(
      items: items,
      productCategoryById: const {
        'p1': 'unknown_cat_1',
        'p2': 'unknown_cat_2',
        'p3': 'cat_produce',
      },
      categoryLabelById: const {'cat_produce': 'Produce'},
      otherLabel: 'Other',
    );

    expect(groups.map((g) => g.label).toList(), ['Produce', 'Other']);
    expect(groups.last.items.map((i) => i.id).toList(), ['1', '2']);
  });

  test('DefaultEstimatePolicy multiplies known price by item quantity', () {
    final now = DateTime.utc(2026, 12, 30);
    const policy = DefaultEstimatePolicy();
    final estimate = policy.estimate(
      items: const [
        ShoppingItem(
          id: '1',
          rawText: '2 kg rice',
          parsedName: 'rice',
          productId: 'p-rice',
          parsedQuantity: Quantity(2000, Unit.kg),
        ),
        ShoppingItem(
          id: '2',
          rawText: '1 un oil',
          parsedName: 'oil',
          productId: 'p-oil',
          parsedQuantity: Quantity(1000, Unit.un),
        ),
      ],
      lastPrices: {
        'p-rice': KnownPrice(
          price: const Money(500),
          recordedAt: now,
          storeId: 's1',
        ),
        'p-oil': KnownPrice(
          price: const Money(800),
          recordedAt: now,
          storeId: 's1',
        ),
      },
    );

    expect(estimate.known, const Money(1800));
    expect(estimate.itemsWithoutPrice, 0);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_item.dart';
import 'package:my_sweet_home/features/shopping/domain/shopping_category_grouping.dart';

void main() {
  test('groups unbought items alphabetically and puts uncategorized last', () {
    final items = [
      const ShoppingItem(
        id: '1',
        rawText: 'Milk',
        parsedName: 'Milk',
        productId: 'p-milk',
      ),
      const ShoppingItem(
        id: '2',
        rawText: 'Soap',
        parsedName: 'Soap',
        productId: 'p-soap',
      ),
      const ShoppingItem(
        id: '3',
        rawText: 'Mystery item',
        parsedName: 'Mystery item',
      ),
      ShoppingItem(
        id: '4',
        rawText: 'Bought bread',
        parsedName: 'Bought bread',
        productId: 'p-bread',
        boughtAt: DateTime.utc(2026, 12, 28),
      ),
    ];

    final groups = groupShoppingItemsByCategory(
      items: items,
      productCategoryById: const {
        'p-milk': 'dairy',
        'p-soap': 'cleaning',
        'p-bread': 'bakery',
      },
      categoryLabelById: const {
        'dairy': 'Dairy',
        'cleaning': 'Cleaning',
        'bakery': 'Bakery',
      },
    );

    expect(groups.map((g) => g.label), ['Cleaning', 'Dairy', 'Other']);
    expect(groups[0].items.map((i) => i.id), ['2']);
    expect(groups[1].items.map((i) => i.id), ['1']);
    expect(groups[2].items.map((i) => i.id), ['3']);
  });
}

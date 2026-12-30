import 'package:my_sweet_home/features/shopping/domain/models/shopping_item.dart';

/// A category section used when Market Mode groups unbought shopping items.
final class ShoppingCategoryGroup {
  const ShoppingCategoryGroup({
    required this.categoryId,
    required this.label,
    required this.items,
  });

  final String categoryId;
  final String label;
  final List<ShoppingItem> items;
}

/// Groups unbought [items] by product category ID for Market Mode aisle browsing.
///
/// Items without a linked product or category are placed under [otherCategoryId].
/// Empty groups are omitted and purchased items are excluded.
List<ShoppingCategoryGroup> groupShoppingItemsByCategory({
  required List<ShoppingItem> items,
  required Map<String, String> productCategoryById,
  required Map<String, String> categoryLabelById,
  String otherCategoryId = 'other',
  String otherLabel = 'Other',
}) {
  final buckets = <String, List<ShoppingItem>>{};
  for (final item in items) {
    if (item.isBought) continue;
    final rawCat = item.productId != null
        ? productCategoryById[item.productId!]
        : null;
    final hasKnownLabel =
        rawCat != null &&
        rawCat.trim().isNotEmpty &&
        (categoryLabelById.isEmpty || categoryLabelById.containsKey(rawCat));
    final catId = hasKnownLabel ? rawCat : otherCategoryId;
    buckets.putIfAbsent(catId, () => <ShoppingItem>[]).add(item);
  }

  final keys = buckets.keys.toList()
    ..sort((a, b) {
      if (a == otherCategoryId) return 1;
      if (b == otherCategoryId) return -1;
      final labelA = categoryLabelById[a] ?? a;
      final labelB = categoryLabelById[b] ?? b;
      return labelA.toLowerCase().compareTo(labelB.toLowerCase());
    });

  return [
    for (final key in keys)
      ShoppingCategoryGroup(
        categoryId: key,
        label: key == otherCategoryId
            ? otherLabel
            : (categoryLabelById[key] ?? otherLabel),
        items: List.unmodifiable(buckets[key]!),
      ),
  ];
}

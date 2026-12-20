import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_item.dart';
import 'package:my_sweet_home/features/shopping/domain/repositories/shopping_list_repository.dart';

class FakeShoppingItemMutationPort implements ShoppingItemMutationPort {
  final Map<String, List<ShoppingItem>> itemsByList = {};
  final List<String> deletedIds = [];

  @override
  Future<Result<void, Failure>> upsertItem(
    String listId,
    ShoppingItem item, {
    int? position,
  }) async {
    final list = itemsByList.putIfAbsent(listId, () => []);
    final idx = list.indexWhere((i) => i.id == item.id);
    if (idx >= 0) {
      list[idx] = item;
    } else {
      list.add(item);
    }
    return const Ok(null);
  }

  @override
  Future<Result<void, Failure>> deleteItems(
    String listId,
    Iterable<String> itemIds,
  ) async {
    final ids = itemIds.toSet();
    deletedIds.addAll(ids);
    itemsByList[listId]?.removeWhere((i) => ids.contains(i.id));
    return const Ok(null);
  }
}

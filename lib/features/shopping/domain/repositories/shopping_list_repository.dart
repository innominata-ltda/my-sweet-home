import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_item.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_list.dart';

abstract interface class ShoppingListRepository {
  Future<Result<List<ShoppingList>, Failure>> getAll();

  Future<Result<ShoppingList, Failure>> getById(String id);

  Future<Result<void, Failure>> save(ShoppingList list);
}

/// Granular item-level mutations that avoid full-list diff-deletes during sync.
abstract interface class ShoppingItemMutationPort {
  Future<Result<void, Failure>> upsertItem(
    String listId,
    ShoppingItem item, {
    int? position,
  });

  Future<Result<void, Failure>> deleteItems(
    String listId,
    Iterable<String> itemIds,
  );
}

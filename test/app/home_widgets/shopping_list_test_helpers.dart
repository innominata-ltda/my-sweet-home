import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_item.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_list.dart';
import 'package:my_sweet_home/features/shopping/domain/repositories/shopping_list_repository.dart';

ShoppingItem buildShoppingTestItem(
  String id,
  String name, {
  DateTime? boughtAt,
}) => ShoppingItem(id: id, rawText: name, parsedName: name, boughtAt: boughtAt);

ShoppingList buildShoppingTestList(
  String id, {
  DateTime? createdAt,
  bool archived = false,
  List<ShoppingItem> items = const [],
}) => ShoppingList(
  id: id,
  name: 'List $id',
  createdAt: createdAt ?? DateTime.utc(2026, 12, 1, 14),
  isArchived: archived,
  items: items,
);

class FakeShoppingTestRepo implements ShoppingListRepository {
  FakeShoppingTestRepo([List<ShoppingList> initial = const []]) {
    for (final list in initial) {
      lists[list.id] = list;
    }
  }

  final Map<String, ShoppingList> lists = <String, ShoppingList>{};
  Failure? getAllFailure;
  Failure? getByIdFailure;
  Failure? saveFailure;
  int saveCalls = 0;

  @override
  Future<Result<List<ShoppingList>, Failure>> getAll() async =>
      getAllFailure != null ? Err(getAllFailure!) : Ok(lists.values.toList());

  @override
  Future<Result<ShoppingList, Failure>> getById(String id) async {
    if (getByIdFailure != null) return Err(getByIdFailure!);
    final list = lists[id];
    return list == null ? Err(NotFoundFailure(what: id)) : Ok(list);
  }

  @override
  Future<Result<void, Failure>> save(ShoppingList list) async {
    saveCalls++;
    if (saveFailure != null) return Err(saveFailure!);
    lists[list.id] = list;
    return const Ok(null);
  }
}

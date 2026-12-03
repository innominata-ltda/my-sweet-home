import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/builders/shopping_list_snapshot_builder.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_item.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_list.dart';
import 'package:my_sweet_home/features/shopping/domain/repositories/shopping_list_repository.dart';

class _FakeShoppingListRepository implements ShoppingListRepository {
  _FakeShoppingListRepository([List<ShoppingList> initial = const []]) {
    for (final list in initial) {
      lists[list.id] = list;
    }
  }

  final Map<String, ShoppingList> lists = <String, ShoppingList>{};
  Failure? getByIdFailure;
  Failure? getAllFailure;
  Failure? saveFailure;
  int saveCalls = 0;

  @override
  Future<Result<List<ShoppingList>, Failure>> getAll() async {
    if (getAllFailure != null) return Err(getAllFailure!);
    return Ok(lists.values.toList(growable: false));
  }

  @override
  Future<Result<ShoppingList, Failure>> getById(String id) async {
    if (getByIdFailure != null) return Err(getByIdFailure!);
    final list = lists[id];
    if (list == null) return Err(NotFoundFailure(what: 'ShoppingList($id)'));
    return Ok(list);
  }

  @override
  Future<Result<void, Failure>> save(ShoppingList list) async {
    saveCalls++;
    if (saveFailure != null) return Err(saveFailure!);
    lists[list.id] = list;
    return const Ok(null);
  }
}

void main() {
  final fixedNow = DateTime.utc(2026, 12, 1, 14, 0);

  ShoppingItem item(
    String id,
    String name, {
    Quantity? qty,
    DateTime? boughtAt,
    String? raw,
  }) => ShoppingItem(
    id: id,
    rawText: raw ?? name,
    parsedName: name,
    parsedQuantity: qty,
    boughtAt: boughtAt,
  );

  ShoppingList makeList(
    String id, {
    String name = 'Groceries',
    bool archived = false,
    List<ShoppingItem> items = const [],
  }) => ShoppingList(
    id: id,
    name: name,
    createdAt: fixedNow,
    isArchived: archived,
    items: items,
  );

  group('ShoppingListSnapshotBuilder', () {
    test(
      'filters unchecked items, caps at 5, sets overflow, formats qty',
      () async {
        final repo = _FakeShoppingListRepository([
          makeList(
            'default',
            items: [
              item('b1', 'Done', boughtAt: fixedNow),
              item('i1', 'Rice', qty: const Quantity(1000, Unit.kg)),
              item('i2', 'Sugar', qty: const Quantity(500000, Unit.g)),
              item('i3', 'Eggs', qty: const Quantity(2000, Unit.un)),
              item('i4', 'Milk', qty: const Quantity(1500, Unit.l)),
              item('i5', 'Salt'),
              item(
                'i6',
                '   ',
                raw: 'Fallback Coffee',
                qty: const Quantity(250, Unit.g),
              ),
              item('i7', 'Bread'),
            ],
          ),
        ]);
        final builder = ShoppingListSnapshotBuilder(
          shoppingListRepository: repo,
        );

        expect(builder.kind, HomeWidgetKind.shoppingList);
        final payload = await builder.buildPayload(
          hideValues: true,
          nowUtc: fixedNow,
        );
        expect(payload, isNotNull);
        expect(payload!['listId'], 'default');
        expect(payload['listName'], 'Groceries');
        expect(payload['totalUnchecked'], 7);
        expect(payload['overflowCount'], 0);
        expect(payload['items'], [
          {'id': 'i1', 'name': 'Rice', 'quantity': '1 kg'},
          {'id': 'i2', 'name': 'Sugar', 'quantity': '500 g'},
          {'id': 'i3', 'name': 'Eggs', 'quantity': '2 un'},
          {'id': 'i4', 'name': 'Milk', 'quantity': '1.5 l'},
          {'id': 'i5', 'name': 'Salt', 'quantity': ''},
          {'id': 'i6', 'name': 'Fallback Coffee', 'quantity': '0.25 g'},
          {'id': 'i7', 'name': 'Bread', 'quantity': ''},
        ]);

        final cappedRepo = _FakeShoppingListRepository([
          makeList(
            'default',
            items: [for (var i = 0; i < 22; i++) item('x$i', 'Item $i')],
          ),
        ]);
        final capped = (await ShoppingListSnapshotBuilder(
          shoppingListRepository: cappedRepo,
        ).buildPayload(hideValues: false, nowUtc: fixedNow))!;
        expect((capped['items'] as List).length, 20);
        expect(capped['overflowCount'], 2);

        final repo2 = _FakeShoppingListRepository([
          makeList(
            'default',
            items: [
              item('i6', '  ', raw: 'Coffee', qty: const Quantity(250, Unit.g)),
              item('i8', 'Tea', qty: const Quantity(1000, Unit.pack)),
            ],
          ),
        ]);
        final p2 = await ShoppingListSnapshotBuilder(
          shoppingListRepository: repo2,
        ).buildPayload(hideValues: false, nowUtc: fixedNow);
        expect(p2!['items'], [
          {'id': 'i6', 'name': 'Coffee', 'quantity': '0.25 g'},
          {'id': 'i8', 'name': 'Tea', 'quantity': '1 pack'},
        ]);
      },
    );
  });
}

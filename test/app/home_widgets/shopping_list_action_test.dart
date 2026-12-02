import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/actions/check_shopping_item_widget_action.dart';
import 'package:my_sweet_home/app/home_widgets/builders/shopping_list_snapshot_builder.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_action_dispatcher.dart';
import 'package:my_sweet_home/core/result/result.dart';

import '../../fakes/fake_clock.dart';
import 'shopping_list_test_helpers.dart';

void main() {
  final now = DateTime.utc(2026, 12, 1, 14);
  HomeWidgetAction checkAction(Map<String, String> params) =>
      HomeWidgetAction(domain: 'shopping', verb: 'check', params: params);

  test(
    'builder falls back from archived default list, handles empty and Err',
    () async {
      final repo = FakeShoppingTestRepo([
        buildShoppingTestList(
          'default',
          archived: true,
          items: [buildShoppingTestItem('x', 'Old')],
        ),
        buildShoppingTestList(
          'weekly',
          items: [buildShoppingTestItem('i1', 'Apples')],
        ),
      ]);
      final builder = ShoppingListSnapshotBuilder(shoppingListRepository: repo);
      final p1 = await builder.buildPayload(hideValues: false, nowUtc: now);
      expect(p1!['listId'], 'weekly');
      expect(p1['totalUnchecked'], 1);

      repo.lists['weekly'] = buildShoppingTestList('weekly', archived: true);
      expect(await builder.buildPayload(hideValues: false, nowUtc: now), {
        'listId': 'default',
        'listName': '',
        'totalUnchecked': 0,
        'overflowCount': 0,
        'items': <Object>[],
      });
      repo.getAllFailure = const StorageFailure(detail: 'io');
      expect(
        await builder.buildPayload(hideValues: false, nowUtc: now),
        isNull,
      );
    },
  );

  test(
    'action handles idempotency, unknown ids, custom listId, and Err',
    () async {
      final repo = FakeShoppingTestRepo([
        buildShoppingTestList(
          'custom',
          items: [
            buildShoppingTestItem('a', 'Bread'),
            buildShoppingTestItem('done', 'Eggs', boughtAt: now),
          ],
        ),
      ]);
      final action = CheckShoppingItemWidgetAction(
        shoppingListRepository: repo,
        clock: FakeClock(now),
      );
      await action(checkAction({'id': '  '}));
      await action(checkAction({'id': 'done', 'listId': 'custom'}));
      await action(checkAction({'id': 'missing', 'listId': 'custom'}));
      expect(repo.saveCalls, 0);

      await action(checkAction({'id': 'a', 'listId': 'custom'}));
      expect(repo.lists['custom']!.items.first.boughtAt, now);
      expect(repo.saveCalls, 1);

      repo.getByIdFailure = const StorageFailure(detail: 'read fail');
      await action(checkAction({'id': 'a', 'listId': 'custom'}));

      final r2 = FakeShoppingTestRepo([
        buildShoppingTestList(
          'default',
          items: [buildShoppingTestItem('b', 'Milk')],
        ),
      ])..saveFailure = const StorageFailure(detail: 'save fail');
      await CheckShoppingItemWidgetAction(
        shoppingListRepository: r2,
        clock: FakeClock(now),
      )(checkAction({'id': 'b'}));
      expect(r2.saveCalls, 1);
    },
  );
}

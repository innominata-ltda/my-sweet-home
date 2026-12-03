import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/actions/toggle_checklist_item_widget_action.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_action_dispatcher.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/extras/domain/models/checklist_item.dart';
import 'package:my_sweet_home/features/extras/domain/repositories/checklist_repository.dart';

class _FakeChecklistRepo implements ChecklistRepository {
  _FakeChecklistRepo(this.items);

  final List<ChecklistItem> items;
  final List<String> toggledIds = <String>[];
  Failure? getFailure;

  @override
  Future<Result<List<ChecklistItem>, Failure>> getItems({
    String? roomCategory,
  }) async {
    if (getFailure != null) {
      return Err(getFailure!);
    }
    return Ok(List<ChecklistItem>.unmodifiable(items));
  }

  @override
  Future<Result<ChecklistItem, Failure>> toggleItemMarked(String id) async {
    toggledIds.add(id);
    final index = items.indexWhere((item) => item.id == id);
    final updated = items[index].copyWith(isMarked: !items[index].isMarked);
    items[index] = updated;
    return Ok(updated);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ChecklistItem _item(String id, String title, {bool marked = false}) =>
    ChecklistItem(
      id: id,
      roomCategory: 'Kitchen',
      title: title,
      isMarked: marked,
      position: 0,
    );

void main() {
  group('ToggleChecklistItemWidgetAction', () {
    test('marks pending item and triggers widget refresh', () async {
      final repo = _FakeChecklistRepo([_item('c1', 'Buy kettle')]);
      final refreshed = <HomeWidgetKind>[];
      final dispatcher = HomeWidgetActionDispatcher(
        onRefreshWidget: (kind) async => refreshed.add(kind),
      );
      ToggleChecklistItemWidgetAction(checklistRepository: repo)
          .registerOn(dispatcher);

      final handled = await dispatcher.dispatch(
        Uri.parse('mshwidget://action/checklist/toggle?id=c1'),
      );

      expect(handled, isTrue);
      expect(repo.toggledIds, ['c1']);
      expect(repo.items.single.isMarked, isTrue);
      expect(refreshed, [HomeWidgetKind.firstHomeChecklist]);
    });

    test('is idempotent when item is already marked', () async {
      final repo = _FakeChecklistRepo([
        _item('c1', 'Buy kettle', marked: true),
      ]);
      final action = ToggleChecklistItemWidgetAction(checklistRepository: repo);

      await action(
        HomeWidgetAction(
          domain: 'checklist',
          verb: 'toggle',
          params: const <String, String>{'id': 'c1'},
        ),
      );

      expect(repo.toggledIds, isEmpty);
    });

    test(
      'ignores missing, empty, unknown ids, and repository errors',
      () async {
        final repo = _FakeChecklistRepo([_item('c1', 'Buy kettle')]);
        final action = ToggleChecklistItemWidgetAction(
          checklistRepository: repo,
        );

        await action(HomeWidgetAction(domain: 'checklist', verb: 'toggle'));
        await action(
          HomeWidgetAction(
            domain: 'checklist',
            verb: 'toggle',
            params: const <String, String>{'id': '  '},
          ),
        );
        await action(
          HomeWidgetAction(
            domain: 'checklist',
            verb: 'toggle',
            params: const <String, String>{'id': 'missing'},
          ),
        );

        repo.getFailure = const StorageFailure(detail: 'db error');
        await action(
          HomeWidgetAction(
            domain: 'checklist',
            verb: 'toggle',
            params: const <String, String>{'id': 'c1'},
          ),
        );

        expect(repo.toggledIds, isEmpty);
      },
    );
  });
}

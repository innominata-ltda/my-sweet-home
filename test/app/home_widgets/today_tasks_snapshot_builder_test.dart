import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/actions/complete_task_widget_action.dart';
import 'package:my_sweet_home/app/home_widgets/builders/today_tasks_snapshot_builder.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart'
    show DateTimeRange;

import 'today_tasks_test_helpers.dart';

void main() {
  final now = DateTime.utc(2026, 12, 1, 15);
  DateTime utcHour(int h) => DateTime.utc(2026, 12, 1, h);

  test('builder filters, sorts, caps at 4, handles empty and Err', () async {
    final repo = FakeTodayTaskRepo([
      buildTodayTask('done', 'Done', due: utcHour(10), done: true),
      buildTodayTask('del', 'Deleted', due: utcHour(10), deletedAt: now),
      buildTodayTask('n2', 'Null 2', createdAt: utcHour(10)),
      buildTodayTask('n1', 'Null 1', createdAt: utcHour(9)),
      buildTodayTask('s2', 'Same B', due: utcHour(16), createdAt: utcHour(7)),
      buildTodayTask('s1', 'Same A', due: utcHour(16), createdAt: utcHour(6)),
      buildTodayTask('od', 'Overdue', due: utcHour(12)),
      buildTodayTask('eq', 'Exact', due: now),
    ]);
    final builder = TodayTasksSnapshotBuilder(taskRepository: repo);
    expect(builder.kind, HomeWidgetKind.todayTasks);
    final payload = (await builder.buildPayload(
      hideValues: true,
      nowUtc: now,
    ))!;
    final local = now.toLocal();
    expect(
      repo.lastRange,
      DateTimeRange(
        start: DateTime(local.year, local.month, local.day).toUtc(),
        end: DateTime(
          local.year,
          local.month,
          local.day,
          23,
          59,
          59,
          999,
        ).toUtc(),
      ),
    );
    expect(payload['remainingCount'], 6);
    expect(payload['overflowCount'], 0);
    expect(payload['items'], [
      {'id': 'od', 'title': 'Overdue', 'overdue': true},
      {'id': 'eq', 'title': 'Exact', 'overdue': false},
      {'id': 's1', 'title': 'Same A', 'overdue': false},
      {'id': 's2', 'title': 'Same B', 'overdue': false},
      {'id': 'n1', 'title': 'Null 1', 'overdue': false},
      {'id': 'n2', 'title': 'Null 2', 'overdue': false},
    ]);

    repo.tasks.removeWhere((t) => !t.isCompleted && !t.isDeleted);
    expect(await builder.buildPayload(hideValues: false, nowUtc: now), {
      'remainingCount': 0,
      'overflowCount': 0,
      'items': <Object?>[],
    });
    repo.inRangeErr = const StorageFailure(detail: 'db');
    expect(await builder.buildPayload(hideValues: false, nowUtc: now), isNull);
  });

  test(
    'action handles empty ID, double taps, Err, and thrown errors',
    () async {
      final repo = FakeTodayTaskRepo([
        buildTodayTask('t1', 'Wash', rule: 'r1'),
      ]);
      final action = CompleteTaskWidgetAction(taskRepository: repo);
      await action(buildCompleteTaskAction());
      await action(buildCompleteTaskAction('  '));
      expect(repo.calls, isEmpty);
      await action(buildCompleteTaskAction(' t1 '));
      await action(buildCompleteTaskAction('t1'));
      expect(repo.tasks.where((t) => t.id == 't1_next').length, 1);
      await action(buildCompleteTaskAction('missing'));
      repo.completeErr = const StorageFailure(detail: 'io');
      await action(buildCompleteTaskAction('t1'));
      repo.completeErr = null;
      repo.throwComplete = true;
      await action(buildCompleteTaskAction('t1'));
    },
  );
}

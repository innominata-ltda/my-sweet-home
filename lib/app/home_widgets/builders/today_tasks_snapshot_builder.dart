import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart';
import 'package:my_sweet_home/features/tasks/domain/repositories.dart';

/// Builds the JSON payload for the Today's Tasks home screen widget.
class TodayTasksSnapshotBuilder implements HomeWidgetSnapshotBuilder {
  /// Creates a snapshot builder backed by [taskRepository].
  const TodayTasksSnapshotBuilder({required this.taskRepository});

  /// Maximum number of task rows rendered directly in the widget layout.
  static const int maxVisibleItems = 20;

  /// Repository queried for today's pending tasks.
  final TaskRepository taskRepository;

  @override
  HomeWidgetKind get kind => HomeWidgetKind.todayTasks;

  @override
  Future<Map<String, Object?>?> buildPayload({
    required bool hideValues,
    required DateTime nowUtc,
  }) async {
    final utcNow = nowUtc.toUtc();
    final localNow = utcNow.toLocal();
    final localStart = DateTime(localNow.year, localNow.month, localNow.day);
    final localEnd = DateTime(
      localNow.year,
      localNow.month,
      localNow.day,
      23,
      59,
      59,
      999,
    );

    final result = await taskRepository.inRange(
      DateTimeRange(start: localStart.toUtc(), end: localEnd.toUtc()),
    );

    final List<Task> tasks;
    switch (result) {
      case Err():
        return null;
      case Ok(:final value):
        tasks = value;
    }

    final pending =
        tasks
            .where((task) => !task.isDeleted && !task.isCompleted)
            .toList(growable: false)
          ..sort(_compareTasks);

    final visibleMaps = pending
        .take(maxVisibleItems)
        .map(
          (task) => <String, Object?>{
            'id': task.id,
            'title': task.title,
            'overdue': task.dueAt != null && task.dueAt!.isBefore(utcNow),
          },
        )
        .toList(growable: false);

    final remainingCount = pending.length;
    final overflowCount = remainingCount > maxVisibleItems
        ? remainingCount - maxVisibleItems
        : 0;

    return <String, Object?>{
      'remainingCount': remainingCount,
      'overflowCount': overflowCount,
      'items': visibleMaps,
    };
  }

  static int _compareTasks(Task a, Task b) {
    final aDue = a.dueAt;
    final bDue = b.dueAt;
    if (aDue != null && bDue != null) {
      final dueComparison = aDue.compareTo(bDue);
      if (dueComparison != 0) return dueComparison;
    } else if (aDue != null) {
      return -1;
    } else if (bDue != null) {
      return 1;
    }

    final createdComparison = a.createdAt.compareTo(b.createdAt);
    if (createdComparison != 0) return createdComparison;
    return a.id.compareTo(b.id);
  }
}

import 'package:my_sweet_home/core/notifications/scheduled_notification.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart';

class QuietHours {
  final int startHour;
  final int endHour;
  final int pushToHour;

  const QuietHours({
    this.startHour = 22,
    this.endHour = 7,
    this.pushToHour = 8,
  });

  /// Adjusts time if it falls in night quiet window (RN-152).
  /// Expects and returns local wall-clock time.
  DateTime adjust(DateTime dt) {
    final local = dt.toLocal();
    if (local.hour >= startHour || local.hour < endHour) {
      final targetDate = local.hour >= startHour
          ? local.add(const Duration(days: 1))
          : local;
      return DateTime(
        targetDate.year,
        targetDate.month,
        targetDate.day,
        pushToHour,
        local.minute,
      );
    }
    return local;
  }
}

abstract interface class TaskReminderPlanner {
  List<ScheduledNotification> plan({
    required Task task,
    required DateTime now,
    required QuietHours quiet,
  });
}

class DefaultTaskReminderPlanner implements TaskReminderPlanner {
  final String reminderTitle;

  const DefaultTaskReminderPlanner({this.reminderTitle = 'Task reminder'});

  @override
  List<ScheduledNotification> plan({
    required Task task,
    required DateTime now,
    required QuietHours quiet,
  }) {
    if (task.isCompleted || task.isDeleted || task.dueAt == null) {
      return const [];
    }

    final notifications = <ScheduledNotification>[];
    DateTime targetTime;

    if (task.allDay) {
      targetTime = DateTime(
        task.dueAt!.year,
        task.dueAt!.month,
        task.dueAt!.day,
        9, // Default to 9:00 AM local time for all-day tasks
      );
    } else {
      targetTime = task.dueAt!.toLocal();
    }

    final scheduledTime = quiet.adjust(targetTime);

    if (scheduledTime.isAfter(now)) {
      notifications.add(
        ScheduledNotification(
          id: 'task_${task.id}',
          title: reminderTitle,
          body: task.title,
          scheduledAt: scheduledTime,
          payload: '/tarefas',
        ),
      );
    }

    return notifications;
  }
}

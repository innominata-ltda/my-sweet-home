import 'package:my_sweet_home/core/notifications/notification_scheduler_port.dart';
import 'package:my_sweet_home/core/notifications/scheduled_notification.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/features/tasks/domain/repositories.dart';
import 'package:my_sweet_home/features/tasks/domain/task_reminder_planner.dart';

/// Reschedules upcoming incomplete task reminders after a device boot.
///
/// Silently returns `Ok(null)` when notification permission is not granted so
/// boot recovery never prompts the user.
Future<Result<void, Failure>> rescheduleTaskRemindersAfterBoot({
  required NotificationSchedulerPort scheduler,
  required TaskRepository taskRepository,
  TaskReminderPlanner planner = const DefaultTaskReminderPlanner(),
  Clock clock = const SystemClock(),
  QuietHours quiet = const QuietHours(),
}) async {
  final perm = await scheduler.permission();
  if (perm != PermissionState.granted) {
    return const Ok(null);
  }

  final tasksResult = await taskRepository.allTasksForSync();
  if (tasksResult.isErr) {
    return Err(tasksResult.failureOrNull!);
  }

  final now = clock.nowUtc();
  for (final task in tasksResult.valueOrNull!) {
    final notifications = planner.plan(task: task, now: now, quiet: quiet);
    for (final notification in notifications) {
      final result = await scheduler.schedule(notification);
      if (result.isErr) {
        return result;
      }
    }
  }

  return const Ok(null);
}

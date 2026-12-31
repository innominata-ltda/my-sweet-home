import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/l10n/active_localizations_provider.dart';
import 'package:my_sweet_home/app/notifications/notification_providers.dart';
import 'package:my_sweet_home/core/notifications/scheduled_notification.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/features/task_presets/data/task_preset_providers.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart';
import 'package:my_sweet_home/features/tasks/domain/task_reminder_planner.dart';

/// Builds the [TaskCreatedHook] that schedules task reminders through the
/// notification scheduler after preset-created tasks are committed.
TaskCreatedHook buildAppTaskCreatedHook(Ref ref) {
  final scheduler = ref.watch(notificationSchedulerProvider);
  final clock = ref.watch(clockProvider);
  final planner = taskReminderPlannerFor(
    ref.watch(activeAppLocalizationsProvider),
  );

  return (created) async {
    final perm = await scheduler.permission();
    if (perm != PermissionState.granted) return;
    final now = clock.nowUtc();
    final task = Task(
      id: created.id,
      title: created.title,
      dueAt: created.firstOccurrence,
      allDay: true,
      isCompleted: false,
      recurringRuleId: null,
      sourcePresetId: created.sourcePresetId,
      syncState: SyncState.dirty,
      createdAt: now,
      updatedAt: now,
    );
    final notifications = planner.plan(
      task: task,
      now: clock.nowLocal(),
      quiet: const QuietHours(),
    );
    for (final n in notifications) {
      await scheduler.schedule(n);
    }
  };
}

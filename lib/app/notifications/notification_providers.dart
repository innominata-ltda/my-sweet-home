import 'dart:ui' as ui;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/notifications/adapters/exact_alarm_permission_adapter.dart';
import 'package:my_sweet_home/core/notifications/household_sync_notification_coordinator.dart';
import 'package:my_sweet_home/core/notifications/local_notification_scheduler.dart';
import 'package:my_sweet_home/core/notifications/notification_scheduler_port.dart';
import 'package:my_sweet_home/core/notifications/retention_notification_coordinator.dart';
import 'package:my_sweet_home/core/notifications/retention_notification_planner.dart';
import 'package:my_sweet_home/core/regionalization/regionalization_models.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/features/bills/data/bills_repository_provider.dart';
import 'package:my_sweet_home/features/bills/domain/bill_boot_rescheduler.dart';
import 'package:my_sweet_home/features/bills/domain/reminder_planner.dart';
import 'package:my_sweet_home/features/sync/data/household_repository_provider.dart';
import 'package:my_sweet_home/features/sync/domain/models/household_sync_status.dart';
import 'package:my_sweet_home/features/tasks/data/task_repository_provider.dart';
import 'package:my_sweet_home/features/tasks/domain/task_boot_rescheduler.dart';
import 'package:my_sweet_home/features/tasks/domain/task_reminder_planner.dart';

/// Resolves [AppLocalizations] without a [BuildContext] for notifications and
/// domain reminder planners.
AppLocalizations resolveNotificationLocalizations(
  String localeId, {
  ui.Locale? systemLocale,
}) {
  final descriptor = AppLocaleRegistry.findById(localeId);
  if (descriptor != null) {
    return lookupAppLocalizations(
      ui.Locale(descriptor.languageCode, descriptor.countryCode),
    );
  }
  final effectiveSystemLocale =
      systemLocale ?? ui.PlatformDispatcher.instance.locale;
  final isSupported = AppLocalizations.supportedLocales.any(
    (l) => l.languageCode == effectiveSystemLocale.languageCode,
  );
  return lookupAppLocalizations(
    isSupported
        ? ui.Locale(effectiveSystemLocale.languageCode)
        : const ui.Locale('pt'),
  );
}

/// Builds a [RetentionMessageBuilder] backed by [l10n].
RetentionMessageBuilder retentionMessageBuilderFor(AppLocalizations l10n) {
  return (daysSinceOpen) => RetentionMessage(
    title: l10n.retentionNotificationTitle,
    body: l10n.retentionNotificationBody(daysSinceOpen),
  );
}

/// Builds a [DefaultTaskReminderPlanner] backed by [l10n].
DefaultTaskReminderPlanner taskReminderPlannerFor(AppLocalizations l10n) {
  return DefaultTaskReminderPlanner(
    reminderTitle: l10n.taskReminderNotificationTitle,
  );
}

/// Builds a [DefaultReminderPlanner] backed by [l10n].
DefaultReminderPlanner billReminderPlannerFor(AppLocalizations l10n) {
  return DefaultReminderPlanner(
    advanceTitle: l10n.billReminderAdvanceTitle,
    advanceBodyBuilder: l10n.billReminderAdvanceBody,
    dueTodayTitle: l10n.billReminderDueTodayTitle,
    dueTodayBodyBuilder: l10n.billReminderDueTodayBody,
  );
}

/// Builds [SyncNotificationMessages] backed by [l10n].
SyncNotificationMessages syncNotificationMessagesFor(AppLocalizations l10n) {
  return SyncNotificationMessages(
    updatedTitle: l10n.syncNotificationUpdatedTitle,
    updatedBody: l10n.syncNotificationUpdatedBody,
    failedTitle: l10n.syncNotificationFailedTitle,
    failedBody: l10n.syncNotificationFailedBody,
    memberJoinedTitle: l10n.syncNotificationMemberJoinedTitle,
    memberJoinedBody: l10n.syncNotificationMemberJoinedBody,
  );
}

final notificationLocalizationsProvider = Provider<AppLocalizations>((ref) {
  final localeId = ref.watch(appLocaleProvider);
  return resolveNotificationLocalizations(localeId);
});

final localNotificationsPluginProvider =
    Provider<FlutterLocalNotificationsPlugin>((ref) {
      return FlutterLocalNotificationsPlugin();
    });

final Provider<NotificationSchedulerPort> notificationSchedulerProvider =
    Provider<NotificationSchedulerPort>((ref) {
      final plugin = ref.watch(localNotificationsPluginProvider);
      final l10n = ref.watch(notificationLocalizationsProvider);
      final reschedulers = <Future<Result<void, Failure>> Function()>[];
      final scheduler = LocalNotificationScheduler(
        plugin,
        exactAlarmPermission: ExactAlarmPermissionAdapter(plugin: plugin),
        reschedulers: reschedulers,
        channelName: l10n.notificationChannelRemindersName,
        channelDescription: l10n.notificationChannelRemindersDescription,
      );
      reschedulers
        ..add(() {
          final currentL10n = ref.read(notificationLocalizationsProvider);
          return RetentionNotificationCoordinator(
            scheduler: scheduler,
            settings: ref.read(settingsRepositoryProvider),
            clock: ref.read(clockProvider),
            messageBuilder: retentionMessageBuilderFor(currentL10n),
          ).rescheduleRemainingAfterBoot();
        })
        ..add(() {
          final currentL10n = ref.read(notificationLocalizationsProvider);
          return rescheduleTaskRemindersAfterBoot(
            scheduler: scheduler,
            taskRepository: ref.read(taskRepositoryProvider),
            planner: taskReminderPlannerFor(currentL10n),
            clock: ref.read(clockProvider),
          );
        })
        ..add(() {
          final currentL10n = ref.read(notificationLocalizationsProvider);
          return rescheduleBillRemindersAfterBoot(
            scheduler: scheduler,
            billRepository: ref.read(billRepositoryProvider),
            billPaymentRepository: ref.read(billPaymentRepositoryProvider),
            planner: billReminderPlannerFor(currentL10n),
            clock: ref.read(clockProvider),
          );
        });
      return scheduler;
    });

final retentionNotificationCoordinatorProvider =
    Provider<RetentionNotificationCoordinator>((ref) {
      final l10n = ref.watch(notificationLocalizationsProvider);
      return RetentionNotificationCoordinator(
        scheduler: ref.watch(notificationSchedulerProvider),
        settings: ref.watch(settingsRepositoryProvider),
        clock: ref.watch(clockProvider),
        messageBuilder: retentionMessageBuilderFor(l10n),
      );
    });

final householdSyncNotificationCoordinatorProvider =
    Provider<HouseholdSyncNotificationCoordinator>((ref) {
      final syncCoordinator = ref.watch(householdSyncCoordinatorProvider);
      final householdRepo = ref.watch(householdRepositoryProvider);
      final coordinator = HouseholdSyncNotificationCoordinator(
        scheduler: ref.watch(notificationSchedulerProvider),
        statusStream: syncCoordinator.statusStream.map(
          (status) => SyncNotificationStatusEvent(
            isSynced: status.phase == HouseholdSyncPhase.synced,
            appliedChangesCount: status.lastReport?.appliedChangesCount ?? 0,
            consecutiveFailures: status.consecutiveFailures,
          ),
        ),
        membersStream: householdRepo.watchMembers().map(
          (members) => members
              .map((m) => SyncNotificationMember(id: m.id, name: m.name))
              .toList(growable: false),
        ),
        isEnabled: () =>
            ref.read(settingsRepositoryProvider).isSyncNotificationsEnabled(),
        messages: () => syncNotificationMessagesFor(
          ref.read(notificationLocalizationsProvider),
        ),
        clock: ref.watch(clockProvider),
      );
      ref.onDispose(coordinator.stop);
      return coordinator;
    });

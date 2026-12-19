import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/notifications/adapters/exact_alarm_permission_adapter.dart';
import 'package:my_sweet_home/core/notifications/local_notification_scheduler.dart';
import 'package:my_sweet_home/core/notifications/notification_scheduler_port.dart';
import 'package:my_sweet_home/core/notifications/retention_notification_coordinator.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/settings/settings_providers.dart';
import 'package:my_sweet_home/features/bills/data/bills_repository_provider.dart';
import 'package:my_sweet_home/features/bills/domain/bill_boot_rescheduler.dart';
import 'package:my_sweet_home/features/tasks/data/task_repository_provider.dart';
import 'package:my_sweet_home/features/tasks/domain/task_boot_rescheduler.dart';

final localNotificationsPluginProvider =
    Provider<FlutterLocalNotificationsPlugin>((ref) {
      return FlutterLocalNotificationsPlugin();
    });

final Provider<NotificationSchedulerPort> notificationSchedulerProvider =
    Provider<NotificationSchedulerPort>((ref) {
      final plugin = ref.watch(localNotificationsPluginProvider);
      final reschedulers = <Future<Result<void, Failure>> Function()>[];
      final scheduler = LocalNotificationScheduler(
        plugin,
        exactAlarmPermission: ExactAlarmPermissionAdapter(plugin: plugin),
        reschedulers: reschedulers,
      );
      reschedulers
        ..add(() {
          return RetentionNotificationCoordinator(
            scheduler: scheduler,
            settings: ref.read(settingsRepositoryProvider),
            clock: ref.read(clockProvider),
          ).rescheduleRemainingAfterBoot();
        })
        ..add(() {
          return rescheduleTaskRemindersAfterBoot(
            scheduler: scheduler,
            taskRepository: ref.read(taskRepositoryProvider),
            clock: ref.read(clockProvider),
          );
        })
        ..add(() {
          return rescheduleBillRemindersAfterBoot(
            scheduler: scheduler,
            billRepository: ref.read(billRepositoryProvider),
            billPaymentRepository: ref.read(billPaymentRepositoryProvider),
            clock: ref.read(clockProvider),
          );
        });
      return scheduler;
    });

final retentionNotificationCoordinatorProvider =
    Provider<RetentionNotificationCoordinator>((ref) {
      return RetentionNotificationCoordinator(
        scheduler: ref.watch(notificationSchedulerProvider),
        settings: ref.watch(settingsRepositoryProvider),
      );
    });

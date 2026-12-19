import 'dart:ui' show Locale;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/notifications/local_notification_scheduler.dart';
import 'package:my_sweet_home/core/notifications/notification_providers.dart';
import 'package:my_sweet_home/core/notifications/scheduled_notification.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment.dart';
import 'package:my_sweet_home/features/bills/domain/reminder_planner.dart'
    as bills;
import 'package:my_sweet_home/features/tasks/domain/models.dart';
import 'package:my_sweet_home/features/tasks/domain/task_reminder_planner.dart'
    as tasks;
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class _MockPlugin extends Mock implements FlutterLocalNotificationsPlugin {}

void main() {
  setUpAll(() {
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('America/Sao_Paulo'));
    registerFallbackValue(tz.TZDateTime.now(tz.local));
    registerFallbackValue(const NotificationDetails());
    registerFallbackValue(AndroidScheduleMode.exactAllowWhileIdle);
  });

  group('resolveNotificationLocalizations', () {
    test('resolves explicit pt_BR, system en_US, and unsupported fallback', () {
      final pt = resolveNotificationLocalizations(
        'pt_BR',
        systemLocale: const Locale('en', 'US'),
      );
      expect(pt.localeName, 'pt');
      expect(pt.notificationChannelRemindersName, 'Lembretes');

      final en = resolveNotificationLocalizations(
        'system',
        systemLocale: const Locale('en', 'US'),
      );
      expect(en.localeName, 'en');
      expect(en.notificationChannelRemindersName, 'Reminders');

      final fallback = resolveNotificationLocalizations(
        'system',
        systemLocale: const Locale('fr', 'FR'),
      );
      expect(fallback.localeName, 'pt');
    });
  });

  group('localized notification builders', () {
    final now = DateTime(2026, 6, 1, 8, 0);
    final task = Task(
      id: 't1',
      title: 'Clean kitchen',
      dueAt: DateTime(2026, 6, 5, 14, 0),
      allDay: false,
      isCompleted: false,
      syncState: SyncState.synced,
      createdAt: now,
      updatedAt: now,
    );
    final payment = BillPayment(
      id: 'p1',
      billId: 'b1',
      dueOn: DateTime(2026, 6, 10),
    );

    test('English locale produces English retention, task, and bill copy', () {
      final l10n = lookupAppLocalizations(const Locale('en'));
      final retention = retentionMessageBuilderFor(l10n)(5);
      expect(retention.title, 'Momo missed you!');
      expect(
        retention.body,
        "It's been 5 days since we organized the house together. How about checking your tasks and bills?",
      );

      final taskNotifs = taskReminderPlannerFor(l10n)
          .plan(task: task, now: now, quiet: const tasks.QuietHours());
      expect(taskNotifs.single.title, 'Task reminder');
      expect(taskNotifs.single.body, 'Clean kitchen');

      final billNotifs = billReminderPlannerFor(l10n).plan(
        payment: payment,
        billTitle: 'Water',
        daysBefore: 3,
        now: now,
        quiet: const bills.QuietHours(),
      );
      expect(billNotifs.map((n) => (n.title, n.body)), [
        ('Bill due soon', 'Water is due in 3 days.'),
        ('Bill due today', 'Water is due today.'),
      ]);
    });

    test('Portuguese locale produces Portuguese copy', () {
      final l10n = lookupAppLocalizations(const Locale('pt'));
      final retention = retentionMessageBuilderFor(l10n)(5);
      expect(retention.title, 'A Momo sentiu sua falta!');
      expect(
        retention.body,
        'Faz 5 dias que não organizamos a casa juntos. Que tal conferir suas tarefas e contas?',
      );

      final taskNotifs = taskReminderPlannerFor(l10n)
          .plan(task: task, now: now, quiet: const tasks.QuietHours());
      expect(taskNotifs.single.title, 'Lembrete de tarefa');

      final billNotifs = billReminderPlannerFor(l10n).plan(
        payment: payment,
        billTitle: 'Água',
        daysBefore: 3,
        now: now,
        quiet: const bills.QuietHours(),
      );
      expect(billNotifs.map((n) => (n.title, n.body)), [
        ('Conta a vencer', 'Água vence em 3 dias.'),
        ('Conta vence hoje', 'Água vence hoje.'),
      ]);
    });

    test('default planners keep English defaults', () {
      final taskNotifs = const tasks.DefaultTaskReminderPlanner().plan(
        task: task,
        now: now,
        quiet: const tasks.QuietHours(),
      );
      expect(taskNotifs.single.title, 'Task reminder');

      final billNotifs = const bills.DefaultReminderPlanner().plan(
        payment: payment,
        billTitle: 'Internet',
        daysBefore: 2,
        now: now,
        quiet: const bills.QuietHours(),
      );
      expect(billNotifs.map((n) => (n.title, n.body)), [
        ('Bill due soon', 'Internet is due in 2 days.'),
        ('Bill due today', 'Internet is due today.'),
      ]);
    });
  });

  test(
    'scheduler uses localized channel metadata and keeps ID stable',
    () async {
      final plugin = _MockPlugin();
      NotificationDetails? captured;
      when(
        () => plugin.zonedSchedule(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          scheduledDate: any(named: 'scheduledDate'),
          notificationDetails: any(named: 'notificationDetails'),
          androidScheduleMode: any(named: 'androidScheduleMode'),
          payload: any(named: 'payload'),
        ),
      ).thenAnswer((invocation) async {
        captured =
            invocation.namedArguments[#notificationDetails]
                as NotificationDetails;
      });

      final pt = lookupAppLocalizations(const Locale('pt'));
      final scheduler = LocalNotificationScheduler(
        plugin,
        channelName: pt.notificationChannelRemindersName,
        channelDescription: pt.notificationChannelRemindersDescription,
      );
      final result = await scheduler.schedule(
        ScheduledNotification(
          id: 'chan_test',
          title: 'Aviso',
          body: 'Corpo',
          scheduledAt: DateTime(2026, 6, 5, 10, 0),
        ),
      );

      expect(result.isOk, isTrue);
      expect(captured?.android?.channelId, 'my_sweet_home_reminders');
      expect(captured?.android?.channelName, 'Lembretes');
      expect(
        captured?.android?.channelDescription,
        'Lembretes de vencimento e notificações',
      );
    },
  );
}

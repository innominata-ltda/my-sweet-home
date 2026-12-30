import 'package:my_sweet_home/features/bills/domain/bill_payment.dart';

import 'package:my_sweet_home/core/notifications/scheduled_notification.dart';

class QuietHours {
  final int startHour;
  final int endHour;
  final int pushToHour;

  const QuietHours({
    this.startHour = 22,
    this.endHour = 7,
    this.pushToHour = 8,
  });

  /// Adjusts time if falling within night silence window (RN-140).
  /// Espera e retorna Data/Hora locais.
  DateTime adjust(DateTime dt) {
    if (dt.hour >= startHour || dt.hour < endHour) {
      final targetDate = dt.hour >= startHour
          ? dt.add(const Duration(days: 1))
          : dt;
      return DateTime(
        targetDate.year,
        targetDate.month,
        targetDate.day,
        pushToHour,
        dt.minute,
      );
    }
    return dt;
  }
}

/// PURE. Takes occurrence and returns schedules; does not schedule anything.
abstract interface class ReminderPlanner {
  List<ScheduledNotification> plan({
    required BillPayment payment,
    required String billTitle,
    required int daysBefore,
    required DateTime now,
    required QuietHours quiet,
  });
}

typedef BillAdvanceBodyBuilder = String Function(String billTitle, int days);
typedef BillDueTodayBodyBuilder = String Function(String billTitle);

class DefaultReminderPlanner implements ReminderPlanner {
  final String advanceTitle;
  final BillAdvanceBodyBuilder? advanceBodyBuilder;
  final String dueTodayTitle;
  final BillDueTodayBodyBuilder? dueTodayBodyBuilder;

  const DefaultReminderPlanner({
    this.advanceTitle = 'Bill due soon',
    this.advanceBodyBuilder,
    this.dueTodayTitle = 'Bill due today',
    this.dueTodayBodyBuilder,
  });

  static String _defaultAdvanceBody(String billTitle, int daysBefore) =>
      '$billTitle is due in $daysBefore days.';

  static String _defaultDueTodayBody(String billTitle) =>
      '$billTitle is due today.';

  @override
  List<ScheduledNotification> plan({
    required BillPayment payment,
    required String billTitle,
    required int daysBefore,
    required DateTime now,
    required QuietHours quiet,
  }) {
    if (payment.paidOn != null) {
      return const []; // does not plan for already paid occurrence (RN-134)
    }

    final notifications = <ScheduledNotification>[];

    // dueDate comes as an exact calendar date, usually in UTC (00:00:00Z).
    // Plan notification in local timezone.
    if (daysBefore > 0) {
      final advanceDate = payment.dueOn.subtract(Duration(days: daysBefore));
      final advanceTime = DateTime(
        advanceDate.year,
        advanceDate.month,
        advanceDate.day,
        9,
      );

      if (advanceTime.isAfter(now)) {
        notifications.add(
          ScheduledNotification(
            id: '${payment.id}_advance',
            title: advanceTitle,
            body: (advanceBodyBuilder ?? _defaultAdvanceBody)(
              billTitle,
              daysBefore,
            ),
            scheduledAt: quiet.adjust(advanceTime),
            payload: '/contas',
          ),
        );
      }
    }

    final dueDate = payment.dueOn;
    final dueTime = DateTime(dueDate.year, dueDate.month, dueDate.day, 9);

    if (dueTime.isAfter(now)) {
      notifications.add(
        ScheduledNotification(
          id: '${payment.id}_due',
          title: dueTodayTitle,
          body: (dueTodayBodyBuilder ?? _defaultDueTodayBody)(billTitle),
          scheduledAt: quiet.adjust(dueTime),
          payload: '/contas',
        ),
      );
    }

    return notifications;
  }
}

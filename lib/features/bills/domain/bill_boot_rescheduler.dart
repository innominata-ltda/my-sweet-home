import 'package:my_sweet_home/core/notifications/notification_scheduler_port.dart';
import 'package:my_sweet_home/core/notifications/scheduled_notification.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment_repository.dart';
import 'package:my_sweet_home/features/bills/domain/bill_repository.dart';
import 'package:my_sweet_home/features/bills/domain/reminder_planner.dart';

/// Reschedules upcoming unpaid bill payment reminders after a device boot.
///
/// Silently returns `Ok(null)` when notification permission is not granted so
/// boot recovery never prompts the user.
Future<Result<void, Failure>> rescheduleBillRemindersAfterBoot({
  required NotificationSchedulerPort scheduler,
  required BillRepository billRepository,
  required BillPaymentRepository billPaymentRepository,
  ReminderPlanner planner = const DefaultReminderPlanner(),
  Clock clock = const SystemClock(),
  QuietHours quiet = const QuietHours(),
}) async {
  final perm = await scheduler.permission();
  if (perm != PermissionState.granted) {
    return const Ok(null);
  }

  final billsResult = await billRepository.active();
  if (billsResult.isErr) {
    return Err(billsResult.failureOrNull!);
  }

  final now = clock.nowLocal();
  Failure? firstFailure;
  for (final bill in billsResult.valueOrNull!) {
    final paymentsResult = await billPaymentRepository.historyOf(bill.id);
    if (paymentsResult.isErr) {
      firstFailure ??= paymentsResult.failureOrNull;
      continue;
    }

    for (final payment in paymentsResult.valueOrNull!) {
      final notifications = planner.plan(
        payment: payment,
        billTitle: bill.title,
        daysBefore: bill.noticeDays,
        now: now,
        quiet: quiet,
      );
      for (final notification in notifications) {
        final result = await scheduler.schedule(notification);
        if (result.isErr) {
          firstFailure ??= result.failureOrNull;
        }
      }
    }
  }

  if (firstFailure != null) {
    return Err(firstFailure);
  }
  return const Ok(null);
}

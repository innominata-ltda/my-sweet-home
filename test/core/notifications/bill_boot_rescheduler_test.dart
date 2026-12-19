import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/core/notifications/scheduled_notification.dart';
import 'package:my_sweet_home/core/recurrence/recurrence_rule.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/bills/domain/bill.dart';
import 'package:my_sweet_home/features/bills/domain/bill_boot_rescheduler.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment_repository.dart';
import 'package:my_sweet_home/features/bills/domain/bill_repository.dart';
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/recording_scheduler.dart';

class _MockBillRepository extends Mock implements BillRepository {}

class _MockBillPaymentRepository extends Mock
    implements BillPaymentRepository {}

class _FailingScheduler extends RecordingScheduler {
  _FailingScheduler(this.failure);
  final Failure failure;

  @override
  Future<Result<void, Failure>> schedule(ScheduledNotification n) async =>
      Err(failure);
}

Bill _makeBill({
  required String id,
  required String title,
  int noticeDays = 3,
}) {
  return Bill(
    id: id,
    title: title,
    categoryId: const CategoryId('cat-1'),
    dueDay: 20,
    recurrence: RecurrenceRule.tryParse(
      'FREQ=MONTHLY;INTERVAL=1;BYMONTHDAY=20',
      dtStart: DateTime.utc(2026, 1, 20),
    )!,
    isEstimated: false,
    noticeDays: noticeDays,
  );
}

void main() {
  late FakeClock clock;
  late RecordingScheduler scheduler;
  late _MockBillRepository billRepo;
  late _MockBillPaymentRepository billPaymentRepo;

  setUp(() {
    clock = FakeClock(DateTime.utc(2026, 12, 10, 12, 0));
    scheduler = RecordingScheduler();
    billRepo = _MockBillRepository();
    billPaymentRepo = _MockBillPaymentRepository();
  });

  group('rescheduleBillRemindersAfterBoot', () {
    test('schedules upcoming unpaid bills and skips paid and past', () async {
      final bill = _makeBill(id: 'bill-1', title: 'Electricity');
      final payments = [
        BillPayment(
          id: 'pay-upcoming',
          billId: bill.id,
          dueOn: DateTime.utc(2026, 12, 20),
        ),
        BillPayment(
          id: 'pay-paid',
          billId: bill.id,
          dueOn: DateTime.utc(2026, 12, 22),
          paidOn: DateTime.utc(2026, 12, 10),
        ),
        BillPayment(
          id: 'pay-past',
          billId: bill.id,
          dueOn: DateTime.utc(2026, 12, 1),
        ),
      ];
      when(() => billRepo.active()).thenAnswer((_) async => Ok([bill]));
      when(() => billPaymentRepo.historyOf(bill.id))
          .thenAnswer((_) async => Ok(payments));

      final result = await rescheduleBillRemindersAfterBoot(
        scheduler: scheduler,
        billRepository: billRepo,
        billPaymentRepository: billPaymentRepo,
        clock: clock,
      );

      expect(result.isOk, isTrue);
      expect(
        scheduler.scheduled.map((n) => n.id),
        unorderedEquals(['pay-upcoming_advance', 'pay-upcoming_due']),
      );
      expect(scheduler.requestPermissionCalls, 0);
    });

    test('returns Ok(null) without prompting when permission denied', () async {
      scheduler.setPermission(PermissionState.denied);

      final result = await rescheduleBillRemindersAfterBoot(
        scheduler: scheduler,
        billRepository: billRepo,
        billPaymentRepository: billPaymentRepo,
        clock: clock,
      );

      expect(result.isOk, isTrue);
      expect(scheduler.scheduled, isEmpty);
      expect(scheduler.requestPermissionCalls, 0);
      verifyNever(() => billRepo.active());
    });

    test('propagates Err when billRepository.active fails', () async {
      const failure = StorageFailure(detail: 'bills db error');
      when(() => billRepo.active()).thenAnswer((_) async => const Err(failure));

      final result = await rescheduleBillRemindersAfterBoot(
        scheduler: scheduler,
        billRepository: billRepo,
        billPaymentRepository: billPaymentRepo,
        clock: clock,
      );

      expect(result.isErr, isTrue);
      expect(result.failureOrNull, same(failure));
    });

    test('propagates Err when billPaymentRepository.historyOf fails', () async {
      final bill = _makeBill(id: 'bill-1', title: 'Water');
      const failure = StorageFailure(detail: 'payments db error');
      when(() => billRepo.active()).thenAnswer((_) async => Ok([bill]));
      when(() => billPaymentRepo.historyOf(bill.id))
          .thenAnswer((_) async => const Err(failure));

      final result = await rescheduleBillRemindersAfterBoot(
        scheduler: scheduler,
        billRepository: billRepo,
        billPaymentRepository: billPaymentRepo,
        clock: clock,
      );

      expect(result.isErr, isTrue);
      expect(result.failureOrNull, same(failure));
    });

    test('propagates Err when scheduler.schedule fails', () async {
      const failure = StorageFailure(detail: 'schedule error');
      final failingScheduler = _FailingScheduler(failure);
      final bill = _makeBill(id: 'bill-1', title: 'Internet');
      when(() => billRepo.active()).thenAnswer((_) async => Ok([bill]));
      when(() => billPaymentRepo.historyOf(bill.id)).thenAnswer(
        (_) async => Ok([
          BillPayment(
            id: 'pay-upcoming',
            billId: bill.id,
            dueOn: DateTime.utc(2026, 12, 20),
          ),
        ]),
      );

      final result = await rescheduleBillRemindersAfterBoot(
        scheduler: failingScheduler,
        billRepository: billRepo,
        billPaymentRepository: billPaymentRepo,
        clock: clock,
      );

      expect(result.isErr, isTrue);
      expect(result.failureOrNull, same(failure));
    });
  });
}

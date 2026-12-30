import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/notifications/scheduled_notification.dart';
import 'package:my_sweet_home/core/recurrence/recurrence_rule.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/bills/domain/bill.dart';
import 'package:my_sweet_home/features/bills/domain/bill_boot_rescheduler.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment.dart';
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';

import '../../fakes/fake_bill_payment_repository.dart';
import '../../fakes/fake_bill_repository.dart';
import '../../fakes/fake_clock.dart';
import '../../fakes/fake_notification_scheduler.dart';
import '../../fakes/sequential_id_generator.dart';

class _SelectiveFailPaymentRepo extends FakeBillPaymentRepository {
  final Set<String> failingBillIds;

  _SelectiveFailPaymentRepo(this.failingBillIds);

  @override
  Future<Result<List<BillPayment>, Failure>> historyOf(BillId billId) async {
    if (failingBillIds.contains(billId)) {
      return const Err(StorageFailure(detail: 'history failed'));
    }
    return super.historyOf(billId);
  }
}

void main() {
  test('continues rescheduling remaining bills when one bill fails', () async {
    final billRepo = FakeBillRepository(SequentialIdGenerator());
    final first = (await billRepo.upsert(
      NewBill(
        title: 'Broken Bill',
        categoryId: const CategoryId('cat_housing'),
        dueDay: 10,
        recurrence: RecurrenceRule.tryParse('FREQ=MONTHLY;INTERVAL=1')!,
        amount: const Money(10000),
        isEstimated: false,
      ),
    )).valueOrNull!;
    final second = (await billRepo.upsert(
      NewBill(
        title: 'Healthy Bill',
        categoryId: const CategoryId('cat_housing'),
        dueDay: 15,
        recurrence: RecurrenceRule.tryParse('FREQ=MONTHLY;INTERVAL=1')!,
        amount: const Money(20000),
        isEstimated: false,
      ),
    )).valueOrNull!;

    final paymentRepo = _SelectiveFailPaymentRepo({first.id});
    await paymentRepo.upsertOccurrences([
      BillPayment(
        id: 'p_ok',
        billId: second.id,
        dueOn: DateTime.utc(2026, 3, 15),
      ),
    ]);

    final scheduler = FakeNotificationScheduler()
      ..setPermission(PermissionState.granted);
    final clock = FakeClock(DateTime.utc(2026, 3, 1, 12));

    final result = await rescheduleBillRemindersAfterBoot(
      scheduler: scheduler,
      billRepository: billRepo,
      billPaymentRepository: paymentRepo,
      clock: clock,
    );

    expect(result.isErr, isTrue);
    expect(scheduler.scheduled.map((n) => n.id), contains('p_ok_due'));
  });
}

import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/recurrence/recurrence_rule.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/bills/domain/bill.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment.dart';
import 'package:my_sweet_home/features/bills/domain/status_policy.dart';
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';
import 'package:my_sweet_home/features/expenses/domain/models/year_month.dart';

import '../../fakes/fake_bill_payment_repository.dart';
import '../../fakes/fake_bill_repository.dart';
import '../../fakes/sequential_id_generator.dart';

final dueBillsMonthlyRule = RecurrenceRule.tryParse('FREQ=MONTHLY;INTERVAL=1')!;

class FaultyBillRepository extends FakeBillRepository {
  FaultyBillRepository() : super(SequentialIdGenerator(prefix: 'bill'));

  bool failActive = false;

  @override
  Future<Result<List<Bill>, Failure>> active() async {
    if (failActive) {
      return const Err(StorageFailure(detail: 'bill active read failed'));
    }
    return super.active();
  }
}

class FaultyBillPaymentRepository extends FakeBillPaymentRepository {
  YearMonth? failMonth;
  List<BillPayment>? duplicateIntoBothMonths;

  @override
  Future<Result<List<BillPayment>, Failure>> ofMonth(YearMonth m) async {
    if (failMonth == m) {
      return Err(StorageFailure(detail: 'payment ofMonth $m failed'));
    }
    final result = await super.ofMonth(m);
    if (duplicateIntoBothMonths != null &&
        result is Ok<List<BillPayment>, Failure>) {
      return Ok<List<BillPayment>, Failure>(<BillPayment>[
        ...result.value,
        ...duplicateIntoBothMonths!,
      ]);
    }
    return result;
  }
}

class SkippedAwareStatusPolicy implements BillStatusPolicy {
  SkippedAwareStatusPolicy(this.skippedIds);

  final Set<BillPaymentId> skippedIds;
  final BillStatusPolicy _delegate = DefaultBillStatusPolicy();

  @override
  BillStatus statusOf(BillPayment p, DateTime now) {
    if (skippedIds.contains(p.id)) {
      return BillStatus.skipped;
    }
    return _delegate.statusOf(p, now);
  }
}

Future<Bill> addTestBill(
  FaultyBillRepository billRepo,
  String title, {
  Money? amount,
}) async {
  final result = await billRepo.upsert(
    NewBill(
      title: title,
      categoryId: const CategoryId('cat-home'),
      dueDay: 10,
      recurrence: dueBillsMonthlyRule,
      amount: amount,
      isEstimated: amount == null,
    ),
  );
  return (result as Ok<Bill, Failure>).value;
}

List<Map<String, Object?>> dueBillItemsOf(Map<String, Object?> payload) =>
    (payload['items'] as List<Object?>).cast<Map<String, Object?>>();

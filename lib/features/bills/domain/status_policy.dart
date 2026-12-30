import 'package:my_sweet_home/features/bills/domain/bill_payment.dart';

enum BillStatus { pending, paid, late, skipped }

abstract interface class BillStatusPolicy {
  BillStatus statusOf(BillPayment p, DateTime now);
}

class DefaultBillStatusPolicy implements BillStatusPolicy {
  @override
  BillStatus statusOf(BillPayment p, DateTime now) {
    if (p.paidOn != null) {
      return BillStatus.paid;
    }

    final isUtcDateOnly =
        p.dueOn.isUtc &&
        p.dueOn.hour == 0 &&
        p.dueOn.minute == 0 &&
        p.dueOn.second == 0 &&
        p.dueOn.millisecond == 0 &&
        p.dueOn.microsecond == 0;
    final dueRef = isUtcDateOnly ? p.dueOn : p.dueOn.toLocal();
    final nowLocal = now.toLocal();
    final dueDate = DateTime(dueRef.year, dueRef.month, dueRef.day);
    final today = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);

    if (today.isAfter(dueDate)) {
      return BillStatus.late;
    }

    return BillStatus.pending;
  }
}

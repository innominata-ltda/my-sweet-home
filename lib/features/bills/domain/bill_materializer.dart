import 'package:my_sweet_home/core/id/deterministic_id.dart';
import 'package:my_sweet_home/core/recurrence/materializer.dart';
import 'package:my_sweet_home/core/recurrence/recurrence_rule.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/bills/domain/bill.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment_repository.dart';
import 'package:my_sweet_home/features/bills/domain/bill_repository.dart';
import 'package:my_sweet_home/features/bills/domain/due_date_policy.dart';
import 'package:my_sweet_home/core/time/year_month.dart';

final class BillMaterializer implements RecurrenceMaterializer {
  final BillRepository billRepo;
  final BillPaymentRepository paymentRepo;
  final DueDatePolicy dueDatePolicy;
  final DeterministicIdGenerator deterministicIdGen;

  const BillMaterializer({
    required this.billRepo,
    required this.paymentRepo,
    required this.dueDatePolicy,
    this.deterministicIdGen = const UuidV5DeterministicIdGenerator(),
  });

  @override
  RecurrenceKind get kind => RecurrenceKind.bill;

  @override
  Future<Result<int, Failure>> materializeUpTo(DateTime instant) async {
    final activeBillsResult = await billRepo.active();
    if (activeBillsResult is Err<List<Bill>, Failure>) {
      return Err(activeBillsResult.failure);
    }

    final bills = (activeBillsResult as Ok<List<Bill>, Failure>).value;
    final payments = <BillPayment>[];
    final endDate = DateTime.utc(instant.year, instant.month, instant.day);

    for (final bill in bills) {
      final historyResult = await paymentRepo.historyOf(bill.id);
      final existingPayments = historyResult is Ok<List<BillPayment>, Failure>
          ? historyResult.value
          : <BillPayment>[];

      final latestDue = existingPayments.isNotEmpty
          ? existingPayments
                .map((p) => p.dueOn)
                .reduce((a, b) => a.isAfter(b) ? a : b)
          : null;

      final existingIso = {for (final p in existingPayments) _isoDate(p.dueOn)};
      final dueDates = _generateDueDates(
        bill: bill,
        latestDue: latestDue,
        endDate: endDate,
      );

      for (final dueOn in dueDates) {
        final dueIso = _isoDate(dueOn);
        if (!existingIso.add(dueIso)) continue;
        final paymentId = deterministicIdGen.forOccurrence(bill.id, dueIso);
        payments.add(BillPayment(id: paymentId, billId: bill.id, dueOn: dueOn));
      }
    }

    if (payments.isEmpty) {
      return const Ok(0);
    }

    return paymentRepo.upsertOccurrences(payments);
  }

  List<DateTime> _generateDueDates({
    required Bill bill,
    required DateTime? latestDue,
    required DateTime endDate,
  }) {
    final rule = bill.recurrence;
    final interval = rule.interval < 1 ? 1 : rule.interval;

    switch (rule.frequency) {
      case RecurrenceFrequency.monthly:
        var month = latestDue != null
            ? _advanceMonths(YearMonth.of(latestDue), interval)
            : YearMonth.of(endDate);
        final endMonth = YearMonth.of(endDate);
        final result = <DateTime>[];
        while (month.iso.compareTo(endMonth.iso) <= 0) {
          result.add(
            dueDatePolicy.dueDateFor(dueDay: bill.dueDay, month: month),
          );
          month = _advanceMonths(month, interval);
        }
        return result;

      case RecurrenceFrequency.weekly:
        final stepDays = 7 * interval;
        var current = latestDue != null
            ? DateTime.utc(
                latestDue.year,
                latestDue.month,
                latestDue.day,
              ).add(Duration(days: stepDays))
            : dueDatePolicy.dueDateFor(
                dueDay: bill.dueDay,
                month: YearMonth.of(endDate),
              );
        final result = <DateTime>[];
        while (!current.isAfter(endDate)) {
          result.add(current);
          current = current.add(Duration(days: stepDays));
        }
        return result;

      case RecurrenceFrequency.daily:
        var current = latestDue != null
            ? DateTime.utc(
                latestDue.year,
                latestDue.month,
                latestDue.day,
              ).add(Duration(days: interval))
            : dueDatePolicy.dueDateFor(
                dueDay: bill.dueDay,
                month: YearMonth.of(endDate),
              );
        final result = <DateTime>[];
        while (!current.isAfter(endDate)) {
          result.add(current);
          current = current.add(Duration(days: interval));
        }
        return result;

      case RecurrenceFrequency.yearly:
        final baseMonth = latestDue?.month ?? endDate.month;
        var year = latestDue != null ? latestDue.year + interval : endDate.year;
        final result = <DateTime>[];
        while (true) {
          final dueOn = dueDatePolicy.dueDateFor(
            dueDay: bill.dueDay,
            month: YearMonth.of(DateTime.utc(year, baseMonth)),
          );
          if (dueOn.isAfter(endDate)) break;
          result.add(dueOn);
          year += interval;
        }
        return result;
    }
  }

  static YearMonth _advanceMonths(YearMonth ym, int count) {
    var current = ym;
    for (var i = 0; i < count; i++) {
      current = current.next;
    }
    return current;
  }

  static String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

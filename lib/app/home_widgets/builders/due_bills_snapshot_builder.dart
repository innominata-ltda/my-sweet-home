import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/bills/domain/bill.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment_repository.dart';
import 'package:my_sweet_home/features/bills/domain/bill_repository.dart';
import 'package:my_sweet_home/features/bills/domain/status_policy.dart';
import 'package:my_sweet_home/features/expenses/domain/models/year_month.dart';

/// Maximum number of due bill rows rendered in the 4x2 Android home widget.
const int dueBillsWidgetMaxVisibleItems = 20;

/// Builds the JSON payload for the Due Bills home screen widget.
class DueBillsSnapshotBuilder implements HomeWidgetSnapshotBuilder {
  /// Creates a builder backed by [billRepository], [paymentRepository], and an
  /// optional [statusPolicy] (defaults to [DefaultBillStatusPolicy]).
  DueBillsSnapshotBuilder({
    required this.billRepository,
    required this.paymentRepository,
    BillStatusPolicy? statusPolicy,
  }) : statusPolicy = statusPolicy ?? DefaultBillStatusPolicy();

  /// Repository queried for active recurring bills.
  final BillRepository billRepository;

  /// Repository queried for current and previous month bill payments.
  final BillPaymentRepository paymentRepository;

  /// Policy classifying paid, skipped, pending, and late bill occurrences.
  final BillStatusPolicy statusPolicy;

  @override
  HomeWidgetKind get kind => HomeWidgetKind.dueBills;

  @override
  Future<Map<String, Object?>?> buildPayload({
    required bool hideValues,
    required DateTime nowUtc,
  }) async {
    final List<Bill> activeBills;
    switch (await billRepository.active()) {
      case Ok(:final value):
        activeBills = value;
      case Err():
        return null;
    }

    final yearMonth = YearMonth.of(nowUtc);
    final List<BillPayment> currentPayments;
    switch (await paymentRepository.ofMonth(yearMonth)) {
      case Ok(:final value):
        currentPayments = value;
      case Err():
        return null;
    }

    final List<BillPayment> previousPayments;
    switch (await paymentRepository.ofMonth(yearMonth.previous)) {
      case Ok(:final value):
        previousPayments = value;
      case Err():
        return null;
    }

    final billsById = <BillId, Bill>{
      for (final bill in activeBills) bill.id: bill,
    };

    final deduplicatedPayments = <BillPaymentId, BillPayment>{};
    for (final payment in previousPayments) {
      deduplicatedPayments[payment.id] = payment;
    }
    for (final payment in currentPayments) {
      deduplicatedPayments[payment.id] = payment;
    }

    final allDue = <_DueBillEntry>[];
    for (final payment in deduplicatedPayments.values) {
      final bill = billsById[payment.billId];
      if (bill == null) {
        continue;
      }
      final status = statusPolicy.statusOf(payment, nowUtc);
      if (status == BillStatus.paid || status == BillStatus.skipped) {
        continue;
      }
      allDue.add(_DueBillEntry(bill: bill, payment: payment));
    }

    allDue.sort(_compareDueEntries);

    final today = DateTime.utc(nowUtc.year, nowUtc.month, nowUtc.day);
    final visibleMaps = allDue
        .take(dueBillsWidgetMaxVisibleItems)
        .map(
          (entry) =>
              _serializeEntry(entry, today: today, hideValues: hideValues),
        )
        .toList(growable: false);

    final overflowCount = allDue.length > dueBillsWidgetMaxVisibleItems
        ? allDue.length - dueBillsWidgetMaxVisibleItems
        : 0;

    return <String, Object?>{
      'totalCount': allDue.length,
      'overflowCount': overflowCount,
      'items': visibleMaps,
    };
  }

  static int _compareDueEntries(_DueBillEntry a, _DueBillEntry b) {
    final byDueOn = a.payment.dueOn.compareTo(b.payment.dueOn);
    if (byDueOn != 0) {
      return byDueOn;
    }
    final byTitle = a.bill.title.compareTo(b.bill.title);
    if (byTitle != 0) {
      return byTitle;
    }
    return a.payment.id.compareTo(b.payment.id);
  }

  static Map<String, Object?> _serializeEntry(
    _DueBillEntry entry, {
    required DateTime today,
    required bool hideValues,
  }) {
    final payment = entry.payment;
    final bill = entry.bill;

    final dueUtc = DateTime.utc(
      payment.dueOn.year,
      payment.dueOn.month,
      payment.dueOn.day,
    );
    final diffDays = dueUtc.difference(today).inDays;
    final urgency = diffDays < 0
        ? 'overdue'
        : (diffDays == 0 ? 'today' : 'upcoming');

    final day = payment.dueOn.day.toString().padLeft(2, '0');
    final month = payment.dueOn.month.toString().padLeft(2, '0');
    final dueDay = '$day/$month';

    final Money? amount = payment.paidAmount ?? bill.amount;
    final amountText = amount == null
        ? ''
        : HomeWidgetPrivacyMask.formatOrMask(
            amount.formatPtBr(),
            hideValues: hideValues,
          );

    return <String, Object?>{
      'title': bill.title,
      'dueDay': dueDay,
      'urgency': urgency,
      'amountText': amountText,
    };
  }
}

final class _DueBillEntry {
  const _DueBillEntry({required this.bill, required this.payment});

  final Bill bill;
  final BillPayment payment;
}

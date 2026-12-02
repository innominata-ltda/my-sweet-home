import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/bills/domain/bill.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment_repository.dart';
import 'package:my_sweet_home/features/bills/domain/bill_repository.dart';
import 'package:my_sweet_home/features/bills/domain/status_policy.dart';
import 'package:my_sweet_home/features/expenses/domain/models/month_summary.dart';
import 'package:my_sweet_home/features/expenses/domain/models/year_month.dart';
import 'package:my_sweet_home/features/expenses/domain/repositories/month_summary_repository.dart';
import 'package:my_sweet_home/features/mascot/domain/entities/mascot_config.dart';
import 'package:my_sweet_home/features/mascot/domain/ports/mascot_repository.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart';
import 'package:my_sweet_home/features/tasks/domain/repositories.dart';

typedef _Signal = (String mood, String messageKey, int count, String amount);

/// Builds the JSON payload for the Mascot Momo home screen widget.
class MascotSnapshotBuilder implements HomeWidgetSnapshotBuilder {
  /// Creates a snapshot builder backed by mascot and household repositories.
  MascotSnapshotBuilder({
    required this.mascotRepository,
    required this.monthSummaryRepository,
    required this.billRepository,
    required this.billPaymentRepository,
    required this.taskRepository,
    BillStatusPolicy? statusPolicy,
  }) : statusPolicy = statusPolicy ?? DefaultBillStatusPolicy();

  static const int _budgetWarningPercent = 80;

  /// Repository queried for Momo's customized appearance and display name.
  final MascotRepository mascotRepository;

  /// Repository queried for monthly spending and budget totals.
  final MonthSummaryRepository monthSummaryRepository;

  /// Repository queried for active recurring bills.
  final BillRepository billRepository;

  /// Repository queried for current and previous month bill occurrences.
  final BillPaymentRepository billPaymentRepository;

  /// Repository queried for today's tasks.
  final TaskRepository taskRepository;

  /// Policy classifying paid, skipped, pending, and overdue bills.
  final BillStatusPolicy statusPolicy;

  @override
  HomeWidgetKind get kind => HomeWidgetKind.mascotMomo;

  @override
  Future<Map<String, Object?>?> buildPayload({
    required bool hideValues,
    required DateTime nowUtc,
  }) async {
    final utc = nowUtc.toUtc();
    final config =
        await _safeCall(mascotRepository.loadConfig) ??
        MascotConfig.defaultMomo;
    final overdueBills = await _countOverdueBills(utc);
    final summary = await _safeCall(
      () => monthSummaryRepository.summarize(YearMonth.of(utc)),
    );
    final tasks = await _countTodayTasks(utc);
    final (mood, messageKey, count, amountText) = _resolveSignal(
      overdueBillsCount: overdueBills,
      summary: summary,
      totalTodayTasks: tasks.total,
      pendingTasksCount: tasks.pending,
      hideValues: hideValues,
    );

    return <String, Object?>{
      'name': config.displayName,
      'animal': config.animal.name,
      'palette': config.palette.name,
      'mood': mood,
      'messageKey': messageKey,
      'count': count,
      'amountText': amountText,
    };
  }

  Future<T?> _safeCall<T>(Future<Result<T, Failure>> Function() run) async {
    try {
      return switch (await run()) {
        Ok(:final value) => value,
        Err() => null,
      };
    } on Object {
      return null;
    }
  }

  Future<int> _countOverdueBills(DateTime utc) async {
    final bills = await _safeCall(billRepository.active);
    if (bills == null) return 0;
    final activeIds = <BillId>{
      for (final b in bills)
        if (!b.isPaused) b.id,
    };
    if (activeIds.isEmpty) return 0;

    final month = YearMonth.of(utc);
    final prev =
        await _safeCall(() => billPaymentRepository.ofMonth(month.previous)) ??
        const <BillPayment>[];
    final curr =
        await _safeCall(() => billPaymentRepository.ofMonth(month)) ??
        const <BillPayment>[];

    final dedup = <BillPaymentId, BillPayment>{
      for (final p in prev) p.id: p,
      for (final p in curr) p.id: p,
    };
    var overdue = 0;
    for (final p in dedup.values) {
      if (activeIds.contains(p.billId) &&
          statusPolicy.statusOf(p, utc) == BillStatus.late) {
        overdue++;
      }
    }
    return overdue;
  }

  Future<({int total, int pending})> _countTodayTasks(DateTime utc) async {
    final local = utc.toLocal();
    final start = DateTime(local.year, local.month, local.day);
    final end = DateTime(local.year, local.month, local.day, 23, 59, 59, 999);
    final tasks = await _safeCall(
      () => taskRepository.inRange(
        DateTimeRange(start: start.toUtc(), end: end.toUtc()),
      ),
    );
    if (tasks == null) return (total: 0, pending: 0);

    var total = 0;
    var pending = 0;
    for (final task in tasks) {
      if (task.isDeleted) continue;
      total++;
      if (!task.isCompleted) pending++;
    }
    return (total: total, pending: pending);
  }

  static _Signal _resolveSignal({
    required int overdueBillsCount,
    required MonthSummary? summary,
    required int totalTodayTasks,
    required int pendingTasksCount,
    required bool hideValues,
  }) {
    if (overdueBillsCount > 0) {
      return ('alert', 'overdue_bills', overdueBillsCount, '');
    }

    final budget = summary?.budget;
    if (summary != null && budget != null && budget.cents > 0) {
      final actualCents = summary.actual.cents;
      if (actualCents > budget.cents) {
        final over = hideValues
            ? ''
            : Money(actualCents - budget.cents).formatPtBr();
        return ('alert', 'budget_exceeded', 0, over);
      }
      final usedPct = ((actualCents * 100) ~/ budget.cents).clamp(0, 999);
      if (usedPct >= _budgetWarningPercent) {
        final rem = summary.remaining;
        final amount = (hideValues || rem == null) ? '' : rem.formatPtBr();
        return ('relaxed', 'budget_warning', usedPct, amount);
      }
    }

    if (pendingTasksCount > 0) {
      return ('happy', 'pending_tasks', pendingTasksCount, '');
    }
    if (totalTodayTasks > 0 && pendingTasksCount == 0) {
      return ('celebrating', 'all_done', totalTodayTasks, '');
    }
    return ('happy', 'greeting', 0, '');
  }
}

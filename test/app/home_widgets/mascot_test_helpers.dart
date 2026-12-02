import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/recurrence/recurrence_rule.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/bills/domain/bill.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment_repository.dart';
import 'package:my_sweet_home/features/bills/domain/bill_repository.dart';
import 'package:my_sweet_home/features/bills/domain/status_policy.dart';
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';
import 'package:my_sweet_home/features/expenses/domain/models/month_summary.dart';
import 'package:my_sweet_home/features/expenses/domain/models/year_month.dart';
import 'package:my_sweet_home/features/expenses/domain/repositories/month_summary_repository.dart';
import 'package:my_sweet_home/features/mascot/domain/entities/mascot_config.dart';
import 'package:my_sweet_home/features/mascot/domain/ports/mascot_repository.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart';
import 'package:my_sweet_home/features/tasks/domain/repositories.dart';

final mascotBillRule = RecurrenceRule.tryParse('FREQ=MONTHLY;INTERVAL=1')!;

class ConfigurableMascotRepo implements MascotRepository {
  ConfigurableMascotRepo({this.config = MascotConfig.defaultMomo});
  MascotConfig config;
  Failure? failure;
  bool throwOnLoad = false;

  @override
  Future<Result<MascotConfig, Failure>> loadConfig() async {
    if (throwOnLoad) throw StateError('mascot store unavailable');
    return failure != null ? Err(failure!) : Ok(config);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class ConfigurableMonthSummaryRepo implements MonthSummaryRepository {
  MonthSummary? summary;
  Failure? failure;
  bool throwOnSummarize = false;

  @override
  Future<Result<MonthSummary, Failure>> summarize(YearMonth m) async {
    if (throwOnSummarize) throw StateError('summary unavailable');
    if (failure != null) return Err(failure!);
    return Ok(
      summary ??
          MonthSummary(
            month: m,
            actual: Money.zero,
            byCategory: const [],
            monthsOfHistory: 1,
          ),
    );
  }
}

class ConfigurableBillRepo implements BillRepository {
  List<Bill> bills = <Bill>[];
  Failure? failure;
  bool throwOnActive = false;

  @override
  Future<Result<List<Bill>, Failure>> active() async {
    if (throwOnActive) throw StateError('bill db locked');
    if (failure != null) return Err(failure!);
    return Ok(bills.where((b) => !b.isPaused).toList(growable: false));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class ConfigurableBillPaymentRepo implements BillPaymentRepository {
  List<BillPayment> payments = <BillPayment>[];
  List<BillPayment> duplicateAllMonths = <BillPayment>[];
  YearMonth? failMonth;
  YearMonth? throwMonth;

  @override
  Future<Result<List<BillPayment>, Failure>> ofMonth(YearMonth m) async {
    if (throwMonth == m) throw StateError('payment db locked');
    if (failMonth == m) return Err(StorageFailure(detail: 'failed $m'));
    return Ok([
      ...payments.where((p) => YearMonth.of(p.dueOn.toUtc()) == m),
      ...duplicateAllMonths,
    ]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class ConfigurableTaskRepo implements TaskRepository {
  List<Task> tasks = <Task>[];
  Failure? failure;
  bool throwOnInRange = false;

  @override
  Future<Result<List<Task>, Failure>> inRange(DateTimeRange r) async {
    if (throwOnInRange) throw StateError('task db locked');
    return failure != null ? Err(failure!) : Ok(List<Task>.unmodifiable(tasks));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class SkippedBillStatusPolicy implements BillStatusPolicy {
  SkippedBillStatusPolicy(this.skippedIds);
  final Set<BillPaymentId> skippedIds;
  final BillStatusPolicy _delegate = DefaultBillStatusPolicy();

  @override
  BillStatus statusOf(BillPayment p, DateTime now) => skippedIds.contains(p.id)
      ? BillStatus.skipped
      : _delegate.statusOf(p, now);
}

Bill mascotBill(String id, {bool paused = false}) => Bill(
  id: id,
  title: 'Bill $id',
  categoryId: const CategoryId('cat-home'),
  dueDay: 5,
  recurrence: mascotBillRule,
  amount: const Money(10000),
  isEstimated: false,
  isPaused: paused,
);

BillPayment mascotPayment(
  String id,
  String billId,
  int day, {
  int month = 12,
  bool paid = false,
}) => BillPayment(
  id: id,
  billId: billId,
  dueOn: DateTime.utc(2026, month, day),
  paidOn: paid ? DateTime.utc(2026, month, day) : null,
  paidAmount: paid ? const Money(10000) : null,
);

Task mascotTask(String id, {bool done = false, DateTime? deletedAt}) {
  final base = DateTime.utc(2026, 12, 1, 9);
  return Task(
    id: id,
    title: 'Task $id',
    dueAt: base,
    allDay: false,
    isCompleted: done,
    syncState: SyncState.synced,
    createdAt: base,
    updatedAt: base,
    deletedAt: deletedAt,
  );
}

MonthSummary mascotSummary(
  DateTime nowUtc,
  int actual, [
  int? budget,
  int? remaining,
]) => MonthSummary(
  month: YearMonth.of(nowUtc),
  actual: Money(actual),
  budget: budget == null ? null : Money(budget),
  remaining: remaining == null ? null : Money(remaining),
  byCategory: const [],
  monthsOfHistory: 1,
);

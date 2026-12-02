import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/expenses/domain/models/month_summary.dart';
import 'package:my_sweet_home/features/expenses/domain/models/year_month.dart';
import 'package:my_sweet_home/features/expenses/domain/repositories/month_summary_repository.dart';
import 'package:my_sweet_home/features/extras/domain/models/savings_goal.dart';
import 'package:my_sweet_home/features/extras/domain/repositories/savings_goal_repository.dart';

/// Builds the JSON payload for the Economy Goal home screen widget.
class EconomyGoalSnapshotBuilder implements HomeWidgetSnapshotBuilder {
  /// Creates a builder backed by [savingsGoalRepository] and
  /// [monthSummaryRepository].
  const EconomyGoalSnapshotBuilder({
    required this.savingsGoalRepository,
    required this.monthSummaryRepository,
  });

  /// Repository queried for the monthly savings goal target.
  final SavingsGoalRepository savingsGoalRepository;

  /// Repository queried for monthly spending and remaining budget totals.
  final MonthSummaryRepository monthSummaryRepository;

  @override
  HomeWidgetKind get kind => HomeWidgetKind.economyGoal;

  @override
  Future<Map<String, Object?>?> buildPayload({
    required bool hideValues,
    required DateTime nowUtc,
  }) async {
    final month = YearMonth.of(nowUtc.toUtc());
    final Result<SavingsGoal?, Failure> goalResult;
    final Result<MonthSummary, Failure> summaryResult;
    try {
      goalResult = await savingsGoalRepository.getGoal(month);
      summaryResult = await monthSummaryRepository.summarize(month);
    } on Object {
      return null;
    }

    final goal = switch (goalResult) {
      Ok(:final value) => value,
      Err() => null,
    };
    if (goalResult is Err) return null;

    final summary = switch (summaryResult) {
      Ok(:final value) => value,
      Err() => null,
    };
    if (summary == null) return null;

    if (goal == null || goal.target.cents <= 0) {
      return _payload(month.iso, status: 'noGoal');
    }

    final targetCents = goal.target.cents;
    final targetText = HomeWidgetPrivacyMask.formatOrMask(
      goal.target.formatPtBr(),
      hideValues: hideValues,
    );
    // Match NeutralEconomyPolicy: saved equals remaining monthly budget.
    final Money? saved = summary.budget != null ? summary.remaining : null;
    if (saved == null) {
      return _payload(month.iso, status: 'noBudget', targetText: targetText);
    }

    final savedText = HomeWidgetPrivacyMask.formatOrMask(
      saved.formatPtBr(),
      hideValues: hideValues,
    );
    if (saved.cents < 0) {
      return _payload(
        month.iso,
        status: 'exceeded',
        savedText: savedText,
        targetText: targetText,
      );
    }

    final percent = ((saved.cents * 100) ~/ targetCents).clamp(0, 999);
    return _payload(
      month.iso,
      status: saved.cents >= targetCents ? 'completed' : 'active',
      percent: percent,
      progressBar: percent.clamp(0, 100),
      savedText: savedText,
      targetText: targetText,
    );
  }

  static Map<String, Object?> _payload(
    String monthIso, {
    required String status,
    int percent = 0,
    int progressBar = 0,
    String savedText = '',
    String targetText = '',
  }) => <String, Object?>{
    'monthIso': monthIso,
    'status': status,
    'percent': percent,
    'progressBar': progressBar,
    'savedText': savedText,
    'targetText': targetText,
  };
}

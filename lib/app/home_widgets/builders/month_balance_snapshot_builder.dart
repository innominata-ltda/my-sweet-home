import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/expenses/domain/models/month_summary.dart';
import 'package:my_sweet_home/features/expenses/domain/models/year_month.dart';
import 'package:my_sweet_home/features/expenses/domain/repositories/month_summary_repository.dart';

/// Builds the JSON payload for the Month Balance home screen widget.
class MonthBalanceSnapshotBuilder implements HomeWidgetSnapshotBuilder {
  /// Creates a builder backed by [monthSummaryRepository].
  const MonthBalanceSnapshotBuilder({required this.monthSummaryRepository});

  /// Repository queried for monthly spending and budget totals.
  final MonthSummaryRepository monthSummaryRepository;

  @override
  HomeWidgetKind get kind => HomeWidgetKind.monthBalance;

  @override
  Future<Map<String, Object?>?> buildPayload({
    required bool hideValues,
    required DateTime nowUtc,
  }) async {
    final Result<MonthSummary, Failure> result;
    try {
      result = await monthSummaryRepository.summarize(
        YearMonth.of(nowUtc.toUtc()),
      );
    } on Object {
      return null;
    }

    final summary = switch (result) {
      Ok(:final value) => value,
      Err() => null,
    };
    if (summary == null) {
      return null;
    }

    final budget = summary.budget;
    final budgetCents = budget?.cents;
    final actualCents = summary.actual.cents;
    final hasBudget = budgetCents != null && budgetCents > 0;

    final percent = hasBudget
        ? ((actualCents * 100) ~/ budgetCents).clamp(0, 999)
        : 0;
    final progressBar = percent.clamp(0, 100);
    final status = !hasBudget
        ? 'noBudget'
        : (actualCents > budgetCents
              ? 'exceeded'
              : (percent >= 80 ? 'warning' : 'ok'));

    final remaining = summary.remaining;

    return <String, Object?>{
      'monthIso': summary.month.iso,
      'spentText': HomeWidgetPrivacyMask.formatOrMask(
        summary.actual.formatPtBr(),
        hideValues: hideValues,
      ),
      'remainingText': remaining == null
          ? ''
          : HomeWidgetPrivacyMask.formatOrMask(
              remaining.formatPtBr(),
              hideValues: hideValues,
            ),
      'budgetText': budget == null
          ? ''
          : HomeWidgetPrivacyMask.formatOrMask(
              budget.formatPtBr(),
              hideValues: hideValues,
            ),
      'percent': percent,
      'progressBar': progressBar,
      'status': status,
      'hasExpenses': actualCents > 0,
    };
  }
}

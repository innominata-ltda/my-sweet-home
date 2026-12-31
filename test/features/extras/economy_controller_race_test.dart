import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/time/year_month.dart';
import 'package:my_sweet_home/features/expenses/domain/models/month_summary.dart';
import 'package:my_sweet_home/features/expenses/domain/repositories/month_summary_repository.dart';
import 'package:my_sweet_home/features/extras/domain/models/savings_goal.dart';
import 'package:my_sweet_home/features/extras/domain/repositories/savings_goal_repository.dart';
import 'package:my_sweet_home/features/extras/presentation/economy_providers.dart';

class _MockSavingsGoalRepo extends Mock implements SavingsGoalRepository {}

class _MockMonthSummaryRepo extends Mock implements MonthSummaryRepository {}

MonthSummary _summary(YearMonth month, int spentCents) => MonthSummary(
  month: month,
  actual: Money(spentCents),
  byCategory: const [],
  monthsOfHistory: 1,
);

void main() {
  test(
    'EconomyController.load discards stale out-of-order responses',
    () async {
      final goalRepo = _MockSavingsGoalRepo();
      final summaryRepo = _MockMonthSummaryRepo();
      final m1 = YearMonth('2026-01');
      final m2 = YearMonth('2026-02');
      final firstGoal = Completer<Result<SavingsGoal?, Failure>>();

      when(() => goalRepo.getGoal(m1)).thenAnswer((_) => firstGoal.future);
      when(() => goalRepo.getGoal(m2)).thenAnswer(
        (_) async => Ok(SavingsGoal(month: m2, target: const Money(50000))),
      );
      when(() => summaryRepo.summarize(m1))
          .thenAnswer((_) async => Ok(_summary(m1, 10000)));
      when(() => summaryRepo.summarize(m2))
          .thenAnswer((_) async => Ok(_summary(m2, 20000)));

      final controller = EconomyController(
        savingsGoalRepo: goalRepo,
        monthSummaryRepo: summaryRepo,
        initialMonth: m1,
      );
      addTearDown(controller.dispose);

      // Start second load before first finishes.
      await controller.load(m2);
      expect(controller.value.month, m2);
      expect(controller.value.goal?.target, const Money(50000));

      // Now let stale first load complete last.
      firstGoal.complete(
        Ok(SavingsGoal(month: m1, target: const Money(99999))),
      );
      await Future<void>.delayed(Duration.zero);

      expect(controller.value.month, m2);
      expect(controller.value.goal?.target, const Money(50000));
    },
  );
}

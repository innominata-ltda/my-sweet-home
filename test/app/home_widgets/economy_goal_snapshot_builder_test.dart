import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/builders/economy_goal_snapshot_builder.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/expenses/domain/models/month_summary.dart';
import 'package:my_sweet_home/features/expenses/domain/models/year_month.dart';
import 'package:my_sweet_home/features/expenses/domain/repositories/month_summary_repository.dart';
import 'package:my_sweet_home/features/extras/domain/models/savings_goal.dart';
import 'package:my_sweet_home/features/extras/domain/repositories/savings_goal_repository.dart';

class _GoalRepo implements SavingsGoalRepository {
  _GoalRepo(this.fn);
  final Future<Result<SavingsGoal?, Failure>> Function(YearMonth m) fn;
  final requested = <YearMonth>[];
  @override
  Future<Result<SavingsGoal?, Failure>> getGoal(YearMonth m) {
    requested.add(m);
    return fn(m);
  }

  @override
  Future<Result<SavingsGoal, Failure>> setGoal(YearMonth m, Money t) =>
      throw UnimplementedError();
}

class _SumRepo implements MonthSummaryRepository {
  _SumRepo(this.fn);
  final Future<Result<MonthSummary, Failure>> Function(YearMonth m) fn;
  final requested = <YearMonth>[];
  @override
  Future<Result<MonthSummary, Failure>> summarize(YearMonth m) {
    requested.add(m);
    return fn(m);
  }
}

MonthSummary _sum(YearMonth m, {int? b, int? r}) => MonthSummary(
  month: m,
  actual: const Money(100000),
  budget: b == null ? null : Money(b),
  remaining: r == null ? null : Money(r),
  byCategory: const <CategorySlice>[],
  monthsOfHistory: 1,
);

Ok<SavingsGoal?, Failure> _g(YearMonth m, int c) =>
    Ok(SavingsGoal(month: m, target: Money(c)));

Map<String, Object?> _exp(String st, int pct, int bar, String sv, String tg) =>
    {
      'monthIso': '2026-12',
      'status': st,
      'percent': pct,
      'progressBar': bar,
      'savedText': sv,
      'targetText': tg,
    };

Future<Map<String, Object?>?> _run(
  Result<SavingsGoal?, Failure> Function(YearMonth m) g,
  Result<MonthSummary, Failure> Function(YearMonth m) s, {
  bool hide = false,
}) => EconomyGoalSnapshotBuilder(
  savingsGoalRepository: _GoalRepo((m) async => g(m)),
  monthSummaryRepository: _SumRepo((m) async => s(m)),
).buildPayload(hideValues: hide, nowUtc: DateTime.utc(2026, 12, 1, 2, 0));

void main() {
  final now = DateTime.utc(2026, 12, 1, 2, 0);
  const dec = YearMonth('2026-12');

  group('EconomyGoalSnapshotBuilder', () {
    test('queries UTC YearMonth and builds active payload', () async {
      final g = _GoalRepo((m) async => _g(m, 100000));
      final s = _SumRepo((m) async => Ok(_sum(m, b: 200000, r: 50000)));
      final b = EconomyGoalSnapshotBuilder(
        savingsGoalRepository: g,
        monthSummaryRepository: s,
      );
      expect(b.kind, HomeWidgetKind.economyGoal);
      final p = await b.buildPayload(hideValues: false, nowUtc: now);
      expect(g.requested, const [dec]);
      expect(s.requested, const [dec]);
      expect(p, _exp('active', 50, 50, r'R$ 500,00', r'R$ 1.000,00'));
    });

    test('handles completed >= 100% with clamps', () async {
      final p100 = await _run(
        (m) => _g(m, 100000),
        (m) => Ok(_sum(m, b: 200000, r: 100000)),
      );
      expect(p100, _exp('completed', 100, 100, r'R$ 1.000,00', r'R$ 1.000,00'));

      final pMax = await _run(
        (m) => _g(m, 10000),
        (m) => Ok(_sum(m, b: 200000, r: 150000)),
      );
      expect(pMax, _exp('completed', 999, 100, r'R$ 1.500,00', r'R$ 100,00'));
    });

    test('handles noGoal and zero-target guard', () async {
      for (final target in [null, 0, -500]) {
        final p = await _run(
          (m) => target == null ? const Ok(null) : _g(m, target),
          (m) => Ok(_sum(m, b: 100000, r: 50000)),
        );
        expect(p, _exp('noGoal', 0, 0, '', ''));
      }
    });

    test('handles noBudget and exceeded states', () async {
      final pNoBudget = await _run((m) => _g(m, 80000), (m) => Ok(_sum(m)));
      expect(pNoBudget, _exp('noBudget', 0, 0, '', r'R$ 800,00'));

      final pExceeded = await _run(
        (m) => _g(m, 80000),
        (m) => Ok(_sum(m, b: 100000, r: -20000)),
      );
      expect(pExceeded, _exp('exceeded', 0, 0, r'R$ -200,00', r'R$ 800,00'));
    });

    test('masks values with zero digits when hideValues=true', () async {
      const m = HomeWidgetPrivacyMask.maskedValue;
      for (final (rem, status, pct, saved) in [
        (50000, 'active', 40, m),
        (-25000, 'exceeded', 0, m),
        (null, 'noBudget', 0, ''),
      ]) {
        final p = await _run(
          (m) => _g(m, 123456),
          (m) => Ok(_sum(m, b: rem == null ? null : 200000, r: rem)),
          hide: true,
        );
        expect(p, _exp(status, pct, pct, saved, m));
        expect(p!['savedText'] as String, isNot(matches(RegExp(r'\d'))));
        expect(p['targetText'] as String, isNot(matches(RegExp(r'\d'))));
      }
    });

    test('returns null on Err or thrown exception', () async {
      final errG = await _run(
        (_) => const Err(StorageFailure(detail: 'g')),
        (m) => Ok(_sum(m)),
      );
      final errS = await _run(
        (m) => _g(m, 50000),
        (_) => const Err(StorageFailure(detail: 's')),
      );
      final throwing = EconomyGoalSnapshotBuilder(
        savingsGoalRepository: _GoalRepo(
          (_) => Future<Result<SavingsGoal?, Failure>>.error(StateError('x')),
        ),
        monthSummaryRepository: _SumRepo((m) async => Ok(_sum(m))),
      );
      expect(errG, isNull);
      expect(errS, isNull);
      expect(
        await throwing.buildPayload(hideValues: false, nowUtc: now),
        isNull,
      );
    });
  });
}

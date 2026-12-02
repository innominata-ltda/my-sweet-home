import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/builders/month_balance_snapshot_builder.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/expenses/domain/models/month_summary.dart';
import 'package:my_sweet_home/features/expenses/domain/models/year_month.dart';
import 'package:my_sweet_home/features/expenses/domain/repositories/month_summary_repository.dart';

class _FakeMonthSummaryRepo implements MonthSummaryRepository {
  _FakeMonthSummaryRepo(this.handler);

  final Future<Result<MonthSummary, Failure>> Function(YearMonth month) handler;
  final List<YearMonth> requestedMonths = <YearMonth>[];

  @override
  Future<Result<MonthSummary, Failure>> summarize(YearMonth m) {
    requestedMonths.add(m);
    return handler(m);
  }
}

MonthSummary _summary(
  int actualCents, {
  int? budgetCents,
  int? remainingCents,
  YearMonth month = const YearMonth('2026-12'),
}) => MonthSummary(
  month: month,
  actual: Money(actualCents),
  budget: budgetCents == null ? null : Money(budgetCents),
  remaining: remainingCents == null ? null : Money(remainingCents),
  byCategory: const <CategorySlice>[],
  monthsOfHistory: 1,
);

MonthBalanceSnapshotBuilder _builder(
  Result<MonthSummary, Failure> Function(YearMonth m) fn,
) => MonthBalanceSnapshotBuilder(
  monthSummaryRepository: _FakeMonthSummaryRepo((m) async => fn(m)),
);

void main() {
  final nowUtc = DateTime.utc(2026, 12, 1, 1, 30);

  group('MonthBalanceSnapshotBuilder', () {
    test('queries UTC YearMonth and formats normal ok snapshot', () async {
      final repo = _FakeMonthSummaryRepo(
        (m) async => Ok(
          _summary(50000, budgetCents: 100000, remainingCents: 50000, month: m),
        ),
      );
      final builder = MonthBalanceSnapshotBuilder(monthSummaryRepository: repo);

      expect(builder.kind, HomeWidgetKind.monthBalance);
      final payload = await builder.buildPayload(
        hideValues: false,
        nowUtc: nowUtc,
      );
      expect(repo.requestedMonths, const <YearMonth>[YearMonth('2026-12')]);
      expect(payload, <String, Object?>{
        'monthIso': '2026-12',
        'spentText': r'R$ 500,00',
        'remainingText': r'R$ 500,00',
        'budgetText': r'R$ 1.000,00',
        'percent': 50,
        'progressBar': 50,
        'status': 'ok',
        'hasExpenses': true,
      });
    });

    test('computes warning (>=80%) and exceeded (>100%) with clamps', () async {
      final p80 = await _builder(
        (m) => Ok(
          _summary(80000, budgetCents: 100000, remainingCents: 20000, month: m),
        ),
      ).buildPayload(hideValues: false, nowUtc: nowUtc);
      expect(p80!['status'], 'warning');
      expect(p80['percent'], 80);
      expect(p80['progressBar'], 80);

      final p100 = await _builder(
        (m) => Ok(
          _summary(100000, budgetCents: 100000, remainingCents: 0, month: m),
        ),
      ).buildPayload(hideValues: false, nowUtc: nowUtc);
      expect(p100!['status'], 'warning');
      expect(p100['percent'], 100);
      expect(p100['progressBar'], 100);

      final pOver = await _builder(
        (m) => Ok(
          _summary(
            1500000,
            budgetCents: 100000,
            remainingCents: -1400000,
            month: m,
          ),
        ),
      ).buildPayload(hideValues: false, nowUtc: nowUtc);
      expect(pOver!['status'], 'exceeded');
      expect(pOver['percent'], 999);
      expect(pOver['progressBar'], 100);
      expect(pOver['remainingText'], r'R$ -14.000,00');
    });

    test('handles noBudget, zero-budget guard, and zero expenses', () async {
      final pNone = await _builder((m) => Ok(_summary(0, month: m)))
          .buildPayload(hideValues: false, nowUtc: nowUtc);
      expect(pNone, <String, Object?>{
        'monthIso': '2026-12',
        'spentText': r'R$ 0,00',
        'remainingText': '',
        'budgetText': '',
        'percent': 0,
        'progressBar': 0,
        'status': 'noBudget',
        'hasExpenses': false,
      });

      final pZero = await _builder(
        (m) => Ok(
          _summary(25000, budgetCents: 0, remainingCents: -25000, month: m),
        ),
      ).buildPayload(hideValues: false, nowUtc: nowUtc);
      expect(pZero!['status'], 'noBudget');
      expect(pZero['percent'], 0);
      expect(pZero['progressBar'], 0);
      expect(pZero['hasExpenses'], isTrue);
    });

    test(
      'masks monetary fields with zero digits when hideValues=true',
      () async {
        final builder = _builder(
          (m) => Ok(
            _summary(
              123456,
              budgetCents: 200000,
              remainingCents: 76544,
              month: m,
            ),
          ),
        );
        final payload = await builder.buildPayload(
          hideValues: true,
          nowUtc: nowUtc,
        );
        for (final key in const ['spentText', 'remainingText', 'budgetText']) {
          expect(payload![key], HomeWidgetPrivacyMask.maskedValue);
          expect(payload[key] as String, isNot(matches(RegExp(r'\d'))));
        }
        expect(payload!['status'], 'ok');
      },
    );

    test('returns null on Err result or thrown repository exception', () async {
      final errBuilder = _builder(
        (_) => const Err(StorageFailure(detail: 'db')),
      );
      expect(
        await errBuilder.buildPayload(hideValues: false, nowUtc: nowUtc),
        isNull,
      );

      final throwingBuilder = MonthBalanceSnapshotBuilder(
        monthSummaryRepository: _FakeMonthSummaryRepo(
          (_) =>
              Future<Result<MonthSummary, Failure>>.error(StateError('boom')),
        ),
      );
      expect(
        await throwingBuilder.buildPayload(hideValues: false, nowUtc: nowUtc),
        isNull,
      );
    });
  });
}

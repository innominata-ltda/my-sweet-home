import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/time/year_month.dart';
import 'package:my_sweet_home/data/database/database.dart' as db_pkg;
import 'package:my_sweet_home/data/trash/drift_trash_policy.dart';
import 'package:my_sweet_home/features/expenses/data/recurrence/expense_materializer.dart';
import 'package:my_sweet_home/features/expenses/data/repositories/drift_budget_repository.dart';
import 'package:my_sweet_home/features/expenses/data/repositories/drift_expense_repository.dart';
import 'package:my_sweet_home/features/expenses/data/repositories/drift_month_summary_repository.dart';
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';
import 'package:my_sweet_home/features/expenses/domain/models/expense.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/sequential_id_generator.dart';

void main() {
  late db_pkg.AppDatabase db;
  late FakeClock clock;
  late SequentialIdGenerator idGen;

  setUp(() {
    db = db_pkg.AppDatabase.memory();
    clock = FakeClock(DateTime.utc(2026, 5, 10, 12));
    idGen = SequentialIdGenerator();
  });

  tearDown(() async => db.close());

  test(
    'adding recurring expense materializes initial row with real id and notes',
    () async {
      final repo = DriftExpenseRepository(
        db: db,
        clock: clock,
        idGenerator: idGen,
        trashPolicy: DriftTrashPolicy(db: db, clock: clock),
      );
      final res = await repo.add(
        NewExpense(
          amount: const Money(5000),
          occurredOn: DateTime.utc(2026, 5, 1),
          description: 'Gym',
          notes: 'Annual plan',
        ),
        rrule: 'FREQ=MONTHLY',
      );
      expect(res.isOk, isTrue);
      final created = res.valueOrNull!;
      expect(created.recurringRuleId, isNotNull);
      expect(created.id.value, isNot(created.recurringRuleId));

      final rows = await db.select(db.expenses).get();
      expect(rows, hasLength(1));
      expect(rows.first.id, created.id.value);
      expect(rows.first.notes, 'Annual plan');
    },
  );

  test('future recurring income does not leak into past months', () async {
    final budgetRepo = DriftBudgetRepository(db, clock: clock);
    final summaryRepo = DriftMonthSummaryRepository(db);

    await budgetRepo.saveIncome(
      month: const YearMonth('2026-08'),
      baseIncome: const Money(500000),
      extraIncome: Money.zero,
    );

    final mayBudgets = (await budgetRepo.ofMonth(const YearMonth('2026-05')))
        .valueOrNull!;
    expect(mayBudgets, isEmpty);

    final maySummary = (await summaryRepo.summarize(const YearMonth('2026-05')))
        .valueOrNull!;
    expect(maySummary.budget, isNull);
  });

  test(
    'DriftMonthSummaryRepository includes uncategorized spend slice',
    () async {
      final repo = DriftExpenseRepository(
        db: db,
        clock: clock,
        idGenerator: idGen,
        trashPolicy: DriftTrashPolicy(db: db, clock: clock),
      );
      await repo.add(
        NewExpense(
          amount: const Money(12000),
          occurredOn: DateTime.utc(2026, 5, 5),
        ),
      );
      final summary = (await DriftMonthSummaryRepository(
        db,
      ).summarize(const YearMonth('2026-05'))).valueOrNull!;
      expect(summary.actual.cents, 12000);
      expect(
        summary.byCategory.any(
          (s) =>
              s.categoryId == const CategoryId('uncategorized') &&
              s.actual.cents == 12000,
        ),
        isTrue,
      );
    },
  );

  test(
    'ExpenseMaterializer honors endsOn and isolates malformed rules',
    () async {
      await db
          .into(db.recurringRules)
          .insert(
            db_pkg.RecurringRulesCompanion.insert(
              id: 'bad-rule',
              kind: 'expense',
              rrule: 'FREQ=MONTHLY',
              startsOn: 'not-a-date',
              title: 'Corrupted',
            ),
          );
      await db
          .into(db.recurringRules)
          .insert(
            db_pkg.RecurringRulesCompanion.insert(
              id: 'bounded-rule',
              kind: 'expense',
              rrule: 'FREQ=MONTHLY',
              startsOn: '2026-01-01',
              endsOn: const Value('2026-02-15'),
              amountCents: const Value(3000),
              title: 'Short promo',
            ),
          );

      final materializer = ExpenseMaterializer(db: db, idGenerator: idGen);
      final first = await materializer.materializeUpTo(
        DateTime.utc(2026, 6, 1),
      );
      expect(first.isOk, isTrue);
      expect(first.valueOrNull, 2);

      final second = await materializer.materializeUpTo(
        DateTime.utc(2026, 6, 1),
      );
      expect(second.valueOrNull, 0);
    },
  );
}

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/id/id_generator.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/core/time/year_month.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/trash/drift_trash_policy.dart';
import 'package:my_sweet_home/features/bills/data/repositories/drift_bill_payment_repository.dart';
import 'package:my_sweet_home/features/expenses/data/repositories/drift_budget_repository.dart';
import 'package:my_sweet_home/features/expenses/data/repositories/drift_category_repository.dart';
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';
import 'package:my_sweet_home/features/extras/data/repositories/drift_global_search_repository.dart';
import 'package:my_sweet_home/features/tasks/data/task_dao.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.memory();
  });

  tearDown(() async {
    await db.close();
  });

  test('ofMonth and inRange exclude next-period start boundary', () async {
    await db
        .into(db.bills)
        .insert(
          BillsCompanion.insert(
            id: 'b-1',
            title: 'Rent',
            dueDay: 1,
            isAmountVariable: false,
          ),
        );
    await db
        .into(db.billPayments)
        .insert(
          BillPaymentsCompanion.insert(
            id: 'bp-in',
            billId: const Value('b-1'),
            dueOn: '2026-10-31T23:59:59.000Z',
            status: 'pending',
          ),
        );
    await db
        .into(db.billPayments)
        .insert(
          BillPaymentsCompanion.insert(
            id: 'bp-out',
            billId: const Value('b-1'),
            dueOn: '2026-11-01T00:00:00.000Z',
            status: 'pending',
          ),
        );

    final billRepo = DriftBillPaymentRepository(db);
    final payments = (await billRepo.ofMonth(YearMonth('2026-10')))
        .valueOrNull!;
    expect(payments.map((p) => p.id).toList(), ['bp-in']);

    await db
        .into(db.tasks)
        .insert(
          TasksCompanion.insert(
            id: 't-in',
            title: 'In range',
            dueAt: const Value('2026-10-31T23:59:59.000Z'),
          ),
        );
    await db
        .into(db.tasks)
        .insert(
          TasksCompanion.insert(
            id: 't-out',
            title: 'Out of range',
            dueAt: const Value('2026-11-01T00:00:00.000Z'),
          ),
        );

    final taskDao = TaskDao(
      db: db,
      idGenerator: const UuidV7Generator(),
      clock: const SystemClock(),
      trashPolicy: DriftTrashPolicy.system(db: db),
    );
    final inRange = (await taskDao.inRange(
      DateTimeRange(
        start: DateTime.utc(2026, 10, 1),
        end: DateTime.utc(2026, 11, 1),
      ),
    )).valueOrNull!;
    expect(inRange.map((t) => t.id).toList(), ['t-in']);
  });

  test(
    'DriftBudgetRepository handles duplicate NULL category_id rows',
    () async {
      await db
          .into(db.budgets)
          .insert(
            BudgetsCompanion.insert(
              id: 'bg-1',
              yearMonth: '2026-10',
              categoryId: const Value(null),
              limitCents: 100000,
            ),
          );
      await db
          .into(db.budgets)
          .insert(
            BudgetsCompanion.insert(
              id: 'bg-2',
              yearMonth: '2026-10',
              categoryId: const Value(null),
              limitCents: 200000,
            ),
          );

      final repo = DriftBudgetRepository(db);
      final incomeRes = await repo.getIncome(YearMonth('2026-10'));
      expect(incomeRes.isOk, isTrue);
    },
  );

  test('DriftGlobalSearchRepository escapes LIKE wildcards', () async {
    await db.customStatement(
      "INSERT INTO search_index (kind, target_id, title, body) VALUES "
      "('task', 't-pct', '100% done', ''), ('task', 't-other', '1000 done', '');",
    );

    final repo = DriftGlobalSearchRepository(db);
    final res = (await repo.search('%')).valueOrNull!;
    expect(res.items.map((i) => i.targetId).toList(), ['t-pct']);
  });

  test('DriftCategoryRepository orders by sortOrder then name', () async {
    final repo = DriftCategoryRepository(db, const SystemClock());
    await db
        .into(db.categories)
        .insert(
          CategoriesCompanion.insert(
            id: 'c-b',
            name: 'Beta',
            kind: CategoryKind.expense.name,
            iconKey: 'tag',
            sortOrder: const Value(2),
          ),
        );
    await db
        .into(db.categories)
        .insert(
          CategoriesCompanion.insert(
            id: 'c-a',
            name: 'Alpha',
            kind: CategoryKind.expense.name,
            iconKey: 'tag',
            sortOrder: const Value(1),
          ),
        );

    final all = (await repo.all()).valueOrNull!;
    expect(all.map((c) => c.id.value).toList(), ['c-a', 'c-b']);
  });
}

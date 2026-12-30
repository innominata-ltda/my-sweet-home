import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/recurrence/materializer.dart';
import 'package:my_sweet_home/core/recurrence/recurrence_rule.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/features/bills/data/repositories/drift_bill_payment_repository.dart';
import 'package:my_sweet_home/features/bills/data/repositories/drift_bill_repository.dart';
import 'package:my_sweet_home/features/bills/domain/bill.dart' as domain;
import 'package:my_sweet_home/features/bills/domain/bill_payment.dart'
    as domain;
import 'package:my_sweet_home/features/bills/domain/bill_materializer.dart';
import 'package:my_sweet_home/features/bills/domain/due_date_policy.dart';
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';

void main() {
  late AppDatabase db;
  late DriftBillRepository billRepo;
  late DriftBillPaymentRepository paymentRepo;
  late BillMaterializer materializer;

  setUp(() async {
    db = AppDatabase.memory();
    billRepo = DriftBillRepository(db);
    paymentRepo = DriftBillPaymentRepository(db);
    materializer = BillMaterializer(
      billRepo: billRepo,
      paymentRepo: paymentRepo,
      dueDatePolicy: const StandardDueDatePolicy(),
    );

    await db
        .into(db.categories)
        .insert(
          CategoriesCompanion.insert(
            id: 'cat_housing',
            name: 'Moradia',
            kind: 'expense',
            iconKey: 'home',
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  test('kind is RecurrenceKind.bill', () {
    expect(materializer.kind, RecurrenceKind.bill);
  });

  test('materializeUpTo returns 0 when no active bills exist', () async {
    final result = await materializer.materializeUpTo(
      DateTime.utc(2026, 10, 14),
    );
    expect(result.isOk, isTrue);
    expect(result.valueOrNull, 0);
  });

  test('materializeUpTo generates occurrences and persists payments', () async {
    await billRepo.upsert(
      domain.NewBill(
        title: 'Internet',
        categoryId: const CategoryId('cat_housing'),
        dueDay: 15,
        recurrence: RecurrenceRule.tryParse('FREQ=MONTHLY;INTERVAL=1')!,
        amount: const Money(10000),
        isEstimated: false,
      ),
    );

    final instant = DateTime.utc(2026, 10, 14);
    final result = await materializer.materializeUpTo(instant);
    expect(result.isOk, isTrue);
    expect(result.valueOrNull, greaterThan(0));

    // Verify payments in database
    final rows = await db.select(db.billPayments).get();
    expect(rows, isNotEmpty);
  });

  test(
    'materializeUpTo generates weekly occurrences spaced 7 days apart',
    () async {
      final created = await billRepo.upsert(
        domain.NewBill(
          title: 'Weekly Cleaning',
          categoryId: const CategoryId('cat_housing'),
          dueDay: 1,
          recurrence: RecurrenceRule.tryParse('FREQ=WEEKLY;INTERVAL=1')!,
          amount: const Money(15000),
          isEstimated: false,
        ),
      );
      await paymentRepo.upsertOccurrences([
        domain.BillPayment(
          id: 'w1',
          billId: created.valueOrNull!.id,
          dueOn: DateTime.utc(2026, 10, 1),
        ),
      ]);

      final res = await materializer.materializeUpTo(
        DateTime.utc(2026, 10, 22),
      );
      expect(res.isOk, isTrue);
      final hist = (await paymentRepo.historyOf(
        created.valueOrNull!.id,
      )).valueOrNull!..sort((a, b) => a.dueOn.compareTo(b.dueOn));
      expect(hist.map((p) => p.dueOn).toList(), [
        DateTime.utc(2026, 10, 1),
        DateTime.utc(2026, 10, 8),
        DateTime.utc(2026, 10, 15),
        DateTime.utc(2026, 10, 22),
      ]);
    },
  );

  test(
    'materializeUpTo generates biweekly occurrences spaced 14 days apart',
    () async {
      final created = await billRepo.upsert(
        domain.NewBill(
          title: 'Biweekly Delivery',
          categoryId: const CategoryId('cat_housing'),
          dueDay: 1,
          recurrence: RecurrenceRule.tryParse('FREQ=WEEKLY;INTERVAL=2')!,
          amount: const Money(8000),
          isEstimated: false,
        ),
      );
      await paymentRepo.upsertOccurrences([
        domain.BillPayment(
          id: 'bw1',
          billId: created.valueOrNull!.id,
          dueOn: DateTime.utc(2026, 10, 1),
        ),
      ]);

      final res = await materializer.materializeUpTo(DateTime.utc(2026, 11, 1));
      expect(res.isOk, isTrue);
      final hist = (await paymentRepo.historyOf(
        created.valueOrNull!.id,
      )).valueOrNull!..sort((a, b) => a.dueOn.compareTo(b.dueOn));
      expect(hist.map((p) => p.dueOn).toList(), [
        DateTime.utc(2026, 10, 1),
        DateTime.utc(2026, 10, 15),
        DateTime.utc(2026, 10, 29),
      ]);
    },
  );

  test(
    'materializeUpTo generates yearly occurrences spaced 1 year apart',
    () async {
      final created = await billRepo.upsert(
        domain.NewBill(
          title: 'Annual Tax',
          categoryId: const CategoryId('cat_housing'),
          dueDay: 20,
          recurrence: RecurrenceRule.tryParse('FREQ=YEARLY;INTERVAL=1')!,
          amount: const Money(50000),
          isEstimated: false,
        ),
      );
      await paymentRepo.upsertOccurrences([
        domain.BillPayment(
          id: 'y1',
          billId: created.valueOrNull!.id,
          dueOn: DateTime.utc(2026, 3, 20),
        ),
      ]);

      final res = await materializer.materializeUpTo(DateTime.utc(2028, 4, 1));
      expect(res.isOk, isTrue);
      final hist = (await paymentRepo.historyOf(
        created.valueOrNull!.id,
      )).valueOrNull!..sort((a, b) => a.dueOn.compareTo(b.dueOn));
      expect(hist.map((p) => p.dueOn).toList(), [
        DateTime.utc(2026, 3, 20),
        DateTime.utc(2027, 3, 20),
        DateTime.utc(2028, 3, 20),
      ]);
    },
  );
}

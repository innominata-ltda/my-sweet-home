import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/id/id_generator.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/notifications/notification_scheduler_port.dart';
import 'package:my_sweet_home/core/recurrence/recurrence_rule.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/core/time/year_month.dart';
import 'package:my_sweet_home/core/trash/trash_policy.dart';
import 'package:my_sweet_home/data/database/database.dart' show AppDatabase;
import 'package:my_sweet_home/features/bills/domain/bill.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment_repository.dart';
import 'package:my_sweet_home/features/bills/domain/bill_repository.dart';
import 'package:my_sweet_home/features/bills/domain/pay_bill_use_case.dart';
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';
import 'package:my_sweet_home/features/expenses/domain/models/expense.dart';
import 'package:my_sweet_home/features/expenses/domain/repositories/expense_repository.dart';
import 'package:my_sweet_home/features/extras/data/repositories/drift_checklist_repository.dart';

final class _FakePaymentRepo implements BillPaymentRepository {
  BillPayment payment;
  int markPaidCalls = 0;
  int unmarkPaidCalls = 0;
  _FakePaymentRepo(this.payment);

  @override
  Future<Result<BillPayment?, Failure>> byId(BillPaymentId id) async =>
      Ok(payment);

  @override
  Future<Result<BillPayment, Failure>> markPaid(
    BillPaymentId id, {
    required Money amount,
    required DateTime paidOn,
  }) async {
    markPaidCalls++;
    payment = BillPayment(
      id: payment.id,
      billId: payment.billId,
      dueOn: payment.dueOn,
      paidAmount: amount,
      paidOn: paidOn,
    );
    return Ok(payment);
  }

  @override
  Future<Result<BillPayment, Failure>> unmarkPaid(BillPaymentId id) async {
    unmarkPaidCalls++;
    payment = BillPayment(
      id: payment.id,
      billId: payment.billId,
      dueOn: payment.dueOn,
    );
    return Ok(payment);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _FakeBillRepo implements BillRepository {
  final Bill bill;
  const _FakeBillRepo(this.bill);

  @override
  Future<Result<Bill?, Failure>> byId(BillId id) async => Ok(bill);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _FakeExpenseRepo implements ExpenseRepository {
  bool failAdd = false;
  int addCalls = 0;

  @override
  Future<Result<Expense, Failure>> add(NewExpense e, {String? rrule}) async {
    addCalls++;
    if (failAdd) return const Err(StorageFailure(detail: 'add failed'));
    return Ok(
      Expense(
        id: const ExpenseId('exp-1'),
        amount: e.amount,
        occurredOn: e.occurredOn,
        description: e.description,
        categoryId: e.categoryId,
        billId: e.billId,
        createdAt: e.occurredOn,
      ),
    );
  }

  @override
  Future<Result<TrashTicket, Failure>> remove(ExpenseId id) async =>
      throw UnimplementedError();
  @override
  Future<Result<List<Expense>, Failure>> ofMonth(
    YearMonth m, {
    CategoryId? category,
  }) async => throw UnimplementedError();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _NoopScheduler implements NotificationSchedulerPort {
  @override
  Future<Result<void, Failure>> cancel(String id) async => const Ok(null);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'DefaultPayBillUseCase is idempotent and compensates on failure',
    () async {
      final now = DateTime.utc(2026, 10, 15);
      final payment = BillPayment(id: 'bp-1', billId: 'b-1', dueOn: now);
      final bill = Bill(
        id: 'b-1',
        title: 'Water',
        categoryId: const CategoryId('cat_home'),
        dueDay: 15,
        isEstimated: false,
        noticeDays: 0,
        recurrence: RecurrenceRule.tryParse('FREQ=MONTHLY;INTERVAL=1')!,
      );
      final payRepo = _FakePaymentRepo(payment);
      final expRepo = _FakeExpenseRepo()..failAdd = true;
      final uc = DefaultPayBillUseCase(
        payRepo,
        _FakeBillRepo(bill),
        expRepo,
        _NoopScheduler(),
      );

      final failRes = await uc('bp-1', amount: const Money(5000), paidOn: now);
      expect(failRes.isErr, isTrue);
      expect(payRepo.unmarkPaidCalls, 1);
      expect(payRepo.payment.paidOn, isNull);

      expRepo.failAdd = false;
      final ok1 = await uc('bp-1', amount: const Money(5000), paidOn: now);
      final ok2 = await uc('bp-1', amount: const Money(5000), paidOn: now);
      expect(ok1.isOk, isTrue);
      expect(ok2.isOk, isTrue);
      expect(expRepo.addCalls, 2);
    },
  );

  test('DriftChecklistRepository sentinel prevents resurrection', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final repo = DriftChecklistRepository(
      db: db,
      clock: const SystemClock(),
      idGenerator: const UuidV7Generator(),
    );

    final first = (await repo.getItems()).valueOrNull!;
    expect(first, isNotEmpty);

    await db.delete(db.checklistItems).go();
    final afterEmpty = (await repo.getItems()).valueOrNull!;
    expect(afterEmpty, isEmpty);
  });
}

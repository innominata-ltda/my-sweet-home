import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/recurrence/recurrence_rule.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/bills/domain/bill.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment.dart';
import 'package:my_sweet_home/features/bills/domain/pay_bill_use_case.dart';
import 'package:my_sweet_home/features/bills/domain/reminder_planner.dart';
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';
import 'package:my_sweet_home/core/time/year_month.dart';
import 'package:my_sweet_home/app/dashboard/presentation/due_bills_widget.dart';
import 'package:my_sweet_home/app/dashboard/presentation/due_bills_widget_controller.dart';

import '../../fakes/fake_bill_payment_repository.dart';
import '../../fakes/fake_bill_repository.dart';
import '../../fakes/fake_clock.dart';
import '../../fakes/fake_expense_repository.dart';
import '../../fakes/fake_notification_scheduler.dart';
import '../../fakes/sequential_id_generator.dart';

class _FailingPaymentRepo extends FakeBillPaymentRepository {
  bool failMark = false;
  bool failUnmark = false;

  @override
  Future<Result<BillPayment, Failure>> markPaid(
    BillPaymentId id, {
    required Money amount,
    required DateTime paidOn,
  }) async {
    if (failMark) return const Err(StorageFailure(detail: 'db error'));
    return super.markPaid(id, amount: amount, paidOn: paidOn);
  }

  @override
  Future<Result<BillPayment, Failure>> unmarkPaid(BillPaymentId id) async {
    if (failUnmark) return const Err(StorageFailure(detail: 'db error'));
    return super.unmarkPaid(id);
  }
}

Widget _wrap(Widget child) => MaterialApp(
  locale: const Locale('en'),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  late FakeClock clock;
  late FakeBillRepository billRepo;
  late _FailingPaymentRepo paymentRepo;
  late FakeExpenseRepository expenseRepo;
  late FakeNotificationScheduler scheduler;
  late DueBillsWidgetController controller;
  late String billId;

  setUp(() async {
    clock = FakeClock(DateTime.utc(2026, 12, 28, 12));
    billRepo = FakeBillRepository(SequentialIdGenerator());
    paymentRepo = _FailingPaymentRepo();
    expenseRepo = FakeExpenseRepository(clock);
    scheduler = FakeNotificationScheduler();
    final created = await billRepo.upsert(
      NewBill(
        title: 'Internet',
        amount: const Money(12000),
        dueDay: 28,
        recurrence: RecurrenceRule.tryParse('FREQ=MONTHLY')!,
        isEstimated: false,
        categoryId: const CategoryId('cat-housing'),
      ),
    );
    billId = created.valueOrNull!.id;
    await paymentRepo.upsertOccurrences([
      BillPayment(id: 'p1', billId: billId, dueOn: DateTime.utc(2026, 12, 28)),
    ]);
    controller = DueBillsWidgetController(
      billRepository: billRepo,
      paymentRepository: paymentRepo,
      payBillUseCase: DefaultPayBillUseCase(
        paymentRepo,
        billRepo,
        expenseRepo,
        scheduler,
      ),
      unpayBillUseCase: DefaultUnpayBillUseCase(
        paymentRepo,
        billRepo,
        expenseRepo,
        const DefaultReminderPlanner(),
        scheduler,
        clock,
      ),
      clock: clock,
    );
    await controller.load();
  });

  tearDown(() => controller.dispose());

  testWidgets('marks bill paid and undoes via snackbar', (tester) async {
    int paidCallbacks = 0;
    await tester.pumpWidget(
      _wrap(
        DueBillsWidget(
          controller: controller,
          onBillPaidChanged: () => paidCallbacks++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('due_bill_item_p1')), findsOneWidget);
    await tester.tap(find.byKey(const Key('due_bill_pay_p1')));
    await tester.pumpAndSettle();

    expect(paidCallbacks, 1);
    expect(find.byKey(const Key('due_bill_item_p1')), findsNothing);
    expect(find.text('Bill "Internet" marked as paid.'), findsOneWidget);
    final afterPay = await expenseRepo.ofMonth(const YearMonth('2026-12'));
    expect(afterPay.valueOrNull, hasLength(1));
    expect(scheduler.cancelledIds, containsAll(['p1_advance', 'p1_due']));

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(paidCallbacks, 2);
    expect(find.byKey(const Key('due_bill_item_p1')), findsOneWidget);
    final afterUndo = await expenseRepo.ofMonth(const YearMonth('2026-12'));
    expect(afterUndo.valueOrNull, isEmpty);
  });

  testWidgets('shows localized error snackbar when markPaid fails', (
    tester,
  ) async {
    paymentRepo.failMark = true;
    await tester.pumpWidget(_wrap(DueBillsWidget(controller: controller)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('due_bill_pay_p1')));
    await tester.pumpAndSettle();

    expect(find.text('Could not mark bill as paid.'), findsOneWidget);
    expect(find.byKey(const Key('due_bill_item_p1')), findsOneWidget);
  });
}

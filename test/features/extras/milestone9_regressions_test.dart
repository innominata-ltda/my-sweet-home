import 'package:flutter/material.dart' hide DateTimeRange;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/dashboard/presentation/due_bills_widget.dart';
import 'package:my_sweet_home/app/dashboard/presentation/due_bills_widget_controller.dart';
import 'package:my_sweet_home/app/dashboard/presentation/today_tasks_widget_controller.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/recurrence/recurrence_rule.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/bills/domain/bill.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment.dart';
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart';
import 'package:my_sweet_home/features/tasks/domain/repositories.dart';

import '../../fakes/fake_bill_payment_repository.dart';
import '../../fakes/fake_bill_repository.dart';
import '../../fakes/fake_clock.dart';
import '../../fakes/sequential_id_generator.dart';

class _InMemoryTaskRepo implements TaskRepository {
  _InMemoryTaskRepo(this._tasks);
  final List<Task> _tasks;

  @override
  Future<Result<List<Task>, Failure>> inRange(DateTimeRange range) async =>
      Ok(_tasks);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('DueBillsWidget renders multiple occurrences of same bill', (
    tester,
  ) async {
    final clock = FakeClock(DateTime.utc(2026, 12, 28, 12));
    final billRepo = FakeBillRepository(SequentialIdGenerator());
    final paymentRepo = FakeBillPaymentRepository();
    final bill = (await billRepo.upsert(
      NewBill(
        title: 'Rent',
        amount: const Money(100000),
        dueDay: 28,
        recurrence: RecurrenceRule.tryParse('FREQ=MONTHLY')!,
        isEstimated: false,
        categoryId: const CategoryId('cat-housing'),
      ),
    )).valueOrNull!;
    await paymentRepo.upsertOccurrences([
      BillPayment(id: 'p1', billId: bill.id, dueOn: DateTime.utc(2026, 12, 28)),
      BillPayment(id: 'p2', billId: bill.id, dueOn: DateTime.utc(2026, 12, 29)),
    ]);

    final controller = DueBillsWidgetController(
      billRepository: billRepo,
      paymentRepository: paymentRepo,
      clock: clock,
    );
    addTearDown(controller.dispose);
    await controller.load();

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: DueBillsWidget(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('due_bill_item_p1')), findsOneWidget);
    expect(find.byKey(const Key('due_bill_item_p2')), findsOneWidget);
  });

  test(
    'TodayTasksWidgetController sorts mixed null dueAt transitively',
    () async {
      final t0 = DateTime.utc(2026, 1, 1);
      final tasks = [
        Task(
          id: 'null-old',
          title: 'No due old',
          dueAt: null,
          allDay: true,
          isCompleted: false,
          syncState: SyncState.synced,
          createdAt: t0,
          updatedAt: t0,
        ),
        Task(
          id: 'due-late',
          title: 'Due late',
          dueAt: t0.add(const Duration(days: 5)),
          allDay: false,
          isCompleted: false,
          syncState: SyncState.synced,
          createdAt: t0.add(const Duration(days: 2)),
          updatedAt: t0,
        ),
        Task(
          id: 'due-early',
          title: 'Due early',
          dueAt: t0.add(const Duration(days: 1)),
          allDay: false,
          isCompleted: false,
          syncState: SyncState.synced,
          createdAt: t0.add(const Duration(days: 3)),
          updatedAt: t0,
        ),
        Task(
          id: 'done',
          title: 'Completed',
          dueAt: t0,
          allDay: false,
          isCompleted: true,
          syncState: SyncState.synced,
          createdAt: t0,
          updatedAt: t0,
        ),
      ];

      final controller = TodayTasksWidgetController(
        taskRepository: _InMemoryTaskRepo(tasks),
      );
      addTearDown(controller.dispose);
      await Future<void>.delayed(Duration.zero);

      final state = controller.value as TodayTasksWidgetSuccess;
      expect(state.tasks.map((t) => t.id).toList(), [
        'due-early',
        'due-late',
        'null-old',
        'done',
      ]);
    },
  );
}

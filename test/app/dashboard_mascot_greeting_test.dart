import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/dashboard_screen.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/recurrence/recurrence_rule.dart';
import 'package:my_sweet_home/features/bills/domain/bill.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment.dart';
import 'package:my_sweet_home/features/bills/domain/status_policy.dart';
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';
import 'package:my_sweet_home/features/expenses/domain/models/month_summary.dart';
import 'package:my_sweet_home/features/expenses/domain/models/year_month.dart';
import 'package:my_sweet_home/features/extras/presentation/due_bills_widget_controller.dart';
import 'package:my_sweet_home/features/extras/presentation/month_balance_widget_controller.dart';
import 'package:my_sweet_home/features/extras/presentation/today_tasks_widget_controller.dart';
import 'package:my_sweet_home/features/mascot/domain/entities/mascot_config.dart';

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

DueBillItem _dueBill({required BillStatus status, required String dueLabel}) {
  return DueBillItem(
    bill: Bill(
      id: 'b1',
      title: 'Electricity',
      categoryId: const CategoryId('cat-housing'),
      dueDay: 28,
      recurrence: RecurrenceRule.tryParse('FREQ=MONTHLY')!,
      amount: const Money(15000),
      isEstimated: false,
    ),
    payment: BillPayment(
      id: 'p1',
      billId: 'b1',
      dueOn: DateTime.utc(2026, 12, 28),
    ),
    status: status,
    dueLabel: dueLabel,
  );
}

void main() {
  testWidgets('navigates to /contas when urgent due bills exist', (
    tester,
  ) async {
    String? tappedRoute;
    await tester.pumpWidget(
      _wrap(
        DashboardMascotGreeting(
          config: MascotConfig.defaultMomo,
          monthState: MonthBalanceWidgetSuccess(
            summary: const MonthSummary(
              month: YearMonth('2026-12'),
              actual: Money(10000),
              byCategory: [],
              monthsOfHistory: 1,
            ),
          ),
          tasksState: TodayTasksWidgetSuccess(tasks: const []),
          dueBillsState: DueBillsWidgetSuccess(
            items: [_dueBill(status: BillStatus.late, dueLabel: 'Atrasada')],
          ),
          onTapAction: (r) => tappedRoute = r,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('mascot_greeting_action_label')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('dashboard_mascot_greeting_tap')));
    expect(tappedRoute, '/contas');
  });

  testWidgets('over budget alert takes priority over due bills', (
    tester,
  ) async {
    String? tappedRoute;
    await tester.pumpWidget(
      _wrap(
        DashboardMascotGreeting(
          config: MascotConfig.defaultMomo,
          monthState: MonthBalanceWidgetSuccess(
            summary: const MonthSummary(
              month: YearMonth('2026-12'),
              actual: Money(20000),
              budget: Money(10000),
              remaining: Money(-10000),
              byCategory: [],
              monthsOfHistory: 1,
            ),
          ),
          tasksState: TodayTasksWidgetSuccess(tasks: const []),
          dueBillsState: DueBillsWidgetSuccess(
            items: [_dueBill(status: BillStatus.late, dueLabel: 'Atrasada')],
          ),
          onTapAction: (r) => tappedRoute = r,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('dashboard_mascot_greeting_tap')));
    expect(tappedRoute, '/despesas');
  });
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/notifications/notification_providers.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment_repository.dart';
import 'package:my_sweet_home/features/bills/domain/bill_repository.dart';
import 'package:my_sweet_home/features/bills/domain/pay_bill_use_case.dart';
import 'package:my_sweet_home/features/bills/domain/reminder_planner.dart';
import 'package:my_sweet_home/features/bills/domain/status_policy.dart';
import 'package:my_sweet_home/features/expenses/data/expense_providers.dart';
import 'package:my_sweet_home/app/dashboard/presentation/due_bills_widget_controller.dart';

final dueBillsWidgetControllerProvider =
    Provider.family<DueBillsWidgetController, DueBillsWidgetParams>((
      ref,
      params,
    ) {
      final clock =
          params.clock ?? ref.watch(clockProvider) ?? const SystemClock();
      PayBillUseCase? payBillUseCase;
      UnpayBillUseCase? unpayBillUseCase;
      try {
        final expenseRepo = ref.watch(expenseRepositoryProvider);
        final scheduler = ref.watch(notificationSchedulerProvider);
        payBillUseCase = DefaultPayBillUseCase(
          params.paymentRepository,
          params.billRepository,
          expenseRepo,
          scheduler,
        );
        unpayBillUseCase = DefaultUnpayBillUseCase(
          params.paymentRepository,
          params.billRepository,
          expenseRepo,
          const DefaultReminderPlanner(),
          scheduler,
          clock,
        );
      } catch (_) {
        // Headless widget tests without databaseProvider cannot wire pay use cases.
      }
      final controller = DueBillsWidgetController(
        billRepository: params.billRepository,
        paymentRepository: params.paymentRepository,
        payBillUseCase: payBillUseCase,
        unpayBillUseCase: unpayBillUseCase,
        statusPolicy: params.statusPolicy,
        clock: clock,
        hideValues: params.hideValues,
      );

      try {
        final db = ref.watch(databaseProvider);
        final sub1 = db
            .select(db.bills)
            .watch()
            .listen((_) => controller.load());
        final sub2 = db
            .select(db.billPayments)
            .watch()
            .listen((_) => controller.load());
        ref.onDispose(() {
          sub1.cancel();
          sub2.cancel();
        });
      } catch (_) {}

      ref.onDispose(controller.dispose);
      return controller;
    });

class DueBillsWidgetParams {
  final BillRepository billRepository;
  final BillPaymentRepository paymentRepository;
  final BillStatusPolicy? statusPolicy;
  final Clock? clock;
  final bool hideValues;

  const DueBillsWidgetParams({
    required this.billRepository,
    required this.paymentRepository,
    this.statusPolicy,
    this.clock,
    this.hideValues = false,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DueBillsWidgetParams &&
          runtimeType == other.runtimeType &&
          billRepository == other.billRepository &&
          paymentRepository == other.paymentRepository &&
          statusPolicy == other.statusPolicy &&
          clock == other.clock &&
          hideValues == other.hideValues;

  @override
  int get hashCode =>
      billRepository.hashCode ^
      paymentRepository.hashCode ^
      statusPolicy.hashCode ^
      clock.hashCode ^
      hideValues.hashCode;
}

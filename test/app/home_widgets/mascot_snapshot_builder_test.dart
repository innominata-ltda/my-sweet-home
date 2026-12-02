import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/builders/mascot_snapshot_builder.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/bills/domain/status_policy.dart';
import 'package:my_sweet_home/features/expenses/domain/models/year_month.dart';
import 'package:my_sweet_home/features/mascot/domain/entities/mascot_config.dart';

import 'mascot_test_helpers.dart';

class _Harness {
  final mascot = ConfigurableMascotRepo();
  final summary = ConfigurableMonthSummaryRepo();
  final bill = ConfigurableBillRepo();
  final payment = ConfigurableBillPaymentRepo();
  final task = ConfigurableTaskRepo();

  MascotSnapshotBuilder builder([BillStatusPolicy? policy]) =>
      MascotSnapshotBuilder(
        mascotRepository: mascot,
        monthSummaryRepository: summary,
        billRepository: bill,
        billPaymentRepository: payment,
        taskRepository: task,
        statusPolicy: policy,
      );
}

void main() {
  late _Harness h;
  final now = DateTime.utc(2026, 12, 10, 14, 0);

  setUp(() => h = _Harness());

  group('MascotSnapshotBuilder', () {
    test(
      'AC1: publishes customized mascot config and greeting default',
      () async {
        h.mascot.config = const MascotConfig(
          animal: MascotAnimal.bunny,
          palette: MascotPalette.lavender,
          accessory: MascotAccessory.bow,
          name: '  Luna  ',
        );
        final b = h.builder();
        final p = await b.buildPayload(hideValues: false, nowUtc: now);
        expect(b.kind, HomeWidgetKind.mascotMomo);
        expect(p, {
          'name': 'Luna',
          'animal': 'bunny',
          'palette': 'lavender',
          'mood': 'happy',
          'messageKey': 'greeting',
          'count': 0,
          'amountText': '',
        });
      },
    );

    test(
      'AC3: falls back to defaultMomo on Err, throw, or blank name',
      () async {
        h.mascot.failure = const StorageFailure(detail: 'corrupt settings');
        var p = await h.builder().buildPayload(hideValues: false, nowUtc: now);
        expect(p!['name'], 'Momo');
        expect(p['animal'], 'cat');
        expect(p['palette'], 'rose');

        h.mascot
          ..failure = null
          ..throwOnLoad = true;
        p = await h.builder().buildPayload(hideValues: false, nowUtc: now);
        expect(p!['name'], 'Momo');

        h.mascot
          ..throwOnLoad = false
          ..config = MascotConfig.defaultMomo.copyWith(name: '   ');
        p = await h.builder().buildPayload(hideValues: false, nowUtc: now);
        expect(p!['name'], 'Momo');
      },
    );

    test('prioritizes overdue unpaid bills over budget and tasks', () async {
      h.bill.bills = [
        mascotBill('b1'),
        mascotBill('b2'),
        mascotBill('b3', paused: true),
      ];
      h.payment.duplicateAllMonths = [
        mascotPayment('p-dup', 'b1', 29, month: 11),
      ];
      h.payment.payments = [
        mascotPayment('p-paid', 'b2', 2, paid: true),
        mascotPayment('p-skip', 'b2', 3),
        mascotPayment('p-paused', 'b3', 1),
        mascotPayment('p-future', 'b2', 15),
      ];
      h.summary.summary = mascotSummary(now, 250000, 100000, -150000);
      h.task.tasks = [mascotTask('t1')];

      final b = h.builder(SkippedBillStatusPolicy({'p-skip'}));
      final p = await b.buildPayload(hideValues: false, nowUtc: now);
      expect(p!['mood'], 'alert');
      expect(p['messageKey'], 'overdue_bills');
      expect(p['count'], 1);
      expect(p['amountText'], '');
    });

    test('AC2: budget exceeded and warning sanitize monetary digits', () async {
      h.summary.summary = mascotSummary(now, 135050, 100000, -35050);
      var p = await h.builder().buildPayload(hideValues: false, nowUtc: now);
      expect(p!['mood'], 'alert');
      expect(p['messageKey'], 'budget_exceeded');
      expect(p['count'], 0);
      expect(p['amountText'], r'R$ 350,50');

      p = await h.builder().buildPayload(hideValues: true, nowUtc: now);
      expect(p!['messageKey'], 'budget_exceeded');
      expect(p['amountText'], '');

      h.summary.summary = mascotSummary(now, 80000, 100000, 20000);
      p = await h.builder().buildPayload(hideValues: false, nowUtc: now);
      expect(p!['mood'], 'relaxed');
      expect(p['messageKey'], 'budget_warning');
      expect(p['count'], 80);
      expect(p['amountText'], r'R$ 200,00');

      p = await h.builder().buildPayload(hideValues: true, nowUtc: now);
      expect(p!['amountText'], '');
      expect(RegExp(r'\d').hasMatch(p['amountText']! as String), isFalse);

      h.summary.summary = mascotSummary(now, 85000, 100000);
      p = await h.builder().buildPayload(hideValues: false, nowUtc: now);
      expect(p!['messageKey'], 'budget_warning');
      expect(p['amountText'], '');
    });

    test(
      'resolves pending_tasks, all_done, and tolerates repo faults',
      () async {
        h.summary.summary = mascotSummary(now, 50000, 0);
        h.task.tasks = [
          mascotTask('t1'),
          mascotTask('t2', done: true),
          mascotTask('t3', deletedAt: now),
        ];
        var p = await h.builder().buildPayload(hideValues: false, nowUtc: now);
        expect(p!['mood'], 'happy');
        expect(p['messageKey'], 'pending_tasks');
        expect(p['count'], 1);

        h.task.tasks = [mascotTask('t2', done: true)];
        p = await h.builder().buildPayload(hideValues: false, nowUtc: now);
        expect(p!['mood'], 'celebrating');
        expect(p['messageKey'], 'all_done');
        expect(p['count'], 1);

        h.bill.throwOnActive = true;
        h.payment.failMonth = YearMonth.of(now);
        h.summary.throwOnSummarize = true;
        h.task.failure = const StorageFailure(detail: 'tasks unavailable');
        p = await h.builder().buildPayload(hideValues: true, nowUtc: now);
        expect(p!['mood'], 'happy');
        expect(p['messageKey'], 'greeting');
        expect(p['amountText'], '');

        h.bill
          ..throwOnActive = false
          ..bills = [mascotBill('b1')];
        h.payment
          ..throwMonth = YearMonth.of(now).previous
          ..failMonth = null
          ..payments = [mascotPayment('p-late', 'b1', 1)];
        p = await h.builder().buildPayload(hideValues: false, nowUtc: now);
        expect(p!['messageKey'], 'overdue_bills');
        expect(p['count'], 1);
      },
    );
  });
}

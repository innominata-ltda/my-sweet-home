import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/builders/due_bills_snapshot_builder.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment.dart';
import 'package:my_sweet_home/features/expenses/domain/models/year_month.dart';

import 'due_bills_test_helpers.dart';

void main() {
  late FaultyBillRepository billRepo;
  late FaultyBillPaymentRepository paymentRepo;
  late DueBillsSnapshotBuilder builder;
  final nowUtc = DateTime.utc(2026, 5, 10, 14, 30);

  setUp(() {
    billRepo = FaultyBillRepository();
    paymentRepo = FaultyBillPaymentRepository();
    builder = DueBillsSnapshotBuilder(
      billRepository: billRepo,
      paymentRepository: paymentRepo,
    );
  });

  group('DueBillsSnapshotBuilder status, privacy & faults', () {
    test(
      'excludes paid and skipped bills and deduplicates payments by id',
      () async {
        final paidBill = await addTestBill(
          billRepo,
          'Paid',
          amount: const Money(10000),
        );
        final skippedBill = await addTestBill(
          billRepo,
          'Skipped',
          amount: const Money(10000),
        );
        final dueBill = await addTestBill(
          billRepo,
          'Gas',
          amount: const Money(7500),
        );

        paymentRepo.duplicateIntoBothMonths = [
          BillPayment(
            id: 'p-dup',
            billId: dueBill.id,
            dueOn: DateTime.utc(2026, 5, 12),
          ),
        ];

        await paymentRepo.upsertOccurrences([
          BillPayment(
            id: 'p-paid',
            billId: paidBill.id,
            dueOn: DateTime.utc(2026, 5, 5),
            paidOn: DateTime.utc(2026, 5, 5),
            paidAmount: const Money(10000),
          ),
          BillPayment(
            id: 'p-skipped',
            billId: skippedBill.id,
            dueOn: DateTime.utc(2026, 5, 6),
          ),
        ]);

        final policyBuilder = DueBillsSnapshotBuilder(
          billRepository: billRepo,
          paymentRepository: paymentRepo,
          statusPolicy: SkippedAwareStatusPolicy({'p-skipped'}),
        );

        final payload = await policyBuilder.buildPayload(
          hideValues: false,
          nowUtc: nowUtc,
        );
        expect(payload!['totalCount'], 1);
        expect(dueBillItemsOf(payload).single['title'], 'Gas');
      },
    );

    test('returns empty items payload when all bills are paid', () async {
      final bill = await addTestBill(
        billRepo,
        'Water',
        amount: const Money(8000),
      );
      await paymentRepo.upsertOccurrences([
        BillPayment(
          id: 'p-1',
          billId: bill.id,
          dueOn: DateTime.utc(2026, 5, 8),
          paidOn: DateTime.utc(2026, 5, 8),
          paidAmount: const Money(8000),
        ),
      ]);

      final payload = await builder.buildPayload(
        hideValues: false,
        nowUtc: nowUtc,
      );
      expect(payload, {
        'totalCount': 0,
        'overflowCount': 0,
        'items': <Map<String, Object?>>[],
      });
    });

    test(
      'masks monetary amounts and writes zero digits when hideValues is true',
      () async {
        final electric = await addTestBill(
          billRepo,
          'Electric',
          amount: const Money(89347),
        );
        final internet = await addTestBill(
          billRepo,
          'Fiber',
          amount: const Money(67491),
        );
        final variable = await addTestBill(billRepo, 'Variable');

        await paymentRepo.upsertOccurrences([
          BillPayment(
            id: 'p-1',
            billId: electric.id,
            dueOn: DateTime.utc(2026, 5, 9),
          ),
          BillPayment(
            id: 'p-2',
            billId: internet.id,
            dueOn: DateTime.utc(2026, 5, 11),
          ),
          BillPayment(
            id: 'p-3',
            billId: variable.id,
            dueOn: DateTime.utc(2026, 5, 12),
          ),
        ]);

        final payload = await builder.buildPayload(
          hideValues: true,
          nowUtc: nowUtc,
        );
        final items = dueBillItemsOf(payload!);
        expect(items[0]['amountText'], HomeWidgetPrivacyMask.maskedValue);
        expect(items[1]['amountText'], HomeWidgetPrivacyMask.maskedValue);
        expect(items[2]['amountText'], '');
        for (final item in items) {
          expect(RegExp(r'\d').hasMatch(item['amountText'] as String), isFalse);
        }

        final jsonStr = HomeWidgetSnapshot(
          updatedAtUtc: nowUtc,
          hideValues: true,
          payload: payload,
        ).toJsonString();
        expect(jsonStr, contains(HomeWidgetPrivacyMask.maskedValue));
        for (final forbidden in ['893', '347', '674', '491', r'R$']) {
          expect(jsonStr.contains(forbidden), isFalse);
        }
      },
    );

    test('returns null when active(), current ofMonth(), or previous ofMonth() fails', () async {
      billRepo.failActive = true;
      expect(
        await builder.buildPayload(hideValues: false, nowUtc: nowUtc),
        isNull,
      );
      billRepo.failActive = false;

      paymentRepo.failMonth = YearMonth.of(nowUtc);
      expect(
        await builder.buildPayload(hideValues: false, nowUtc: nowUtc),
        isNull,
      );

      paymentRepo.failMonth = YearMonth.of(nowUtc).previous;
      expect(
        await builder.buildPayload(hideValues: false, nowUtc: nowUtc),
        isNull,
      );
    });
  });
}

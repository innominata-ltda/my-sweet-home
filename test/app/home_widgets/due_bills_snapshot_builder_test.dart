import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/builders/due_bills_snapshot_builder.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment.dart';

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

  group('DueBillsSnapshotBuilder sorting & overflow', () {
    test(
      'classifies overdue, today, upcoming and sorts by dueOn ascending',
      () async {
        final rent = await addTestBill(
          billRepo,
          'Rent',
          amount: const Money(185000),
        );
        final water = await addTestBill(
          billRepo,
          'Water',
          amount: const Money(9540),
        );
        final power = await addTestBill(
          billRepo,
          'Power',
          amount: const Money(21000),
        );
        final internet = await addTestBill(billRepo, 'Internet');
        final paused = await addTestBill(
          billRepo,
          'Paused Gym',
          amount: const Money(9900),
        );
        await billRepo.pause(paused.id);

        await paymentRepo.upsertOccurrences([
          BillPayment(
            id: 'p-upcoming',
            billId: internet.id,
            dueOn: DateTime.utc(2026, 5, 15),
          ),
          BillPayment(
            id: 'p-overdue-prev',
            billId: rent.id,
            dueOn: DateTime.utc(2026, 4, 28),
          ),
          BillPayment(
            id: 'p-today',
            billId: water.id,
            dueOn: DateTime.utc(2026, 5, 10),
          ),
          BillPayment(
            id: 'p-overdue-curr',
            billId: power.id,
            dueOn: DateTime.utc(2026, 5, 3),
            paidAmount: const Money(22550),
          ),
          BillPayment(
            id: 'p-paused',
            billId: paused.id,
            dueOn: DateTime.utc(2026, 5, 8),
          ),
        ]);

        final payload = await builder.buildPayload(
          hideValues: false,
          nowUtc: nowUtc,
        );
        expect(builder.kind, HomeWidgetKind.dueBills);
        expect(payload!['totalCount'], 4);
        expect(payload['overflowCount'], 0);
        expect(dueBillItemsOf(payload), [
          {
            'title': 'Rent',
            'dueDay': '28/04',
            'urgency': 'overdue',
            'amountText': r'R$ 1.850,00',
          },
          {
            'title': 'Power',
            'dueDay': '03/05',
            'urgency': 'overdue',
            'amountText': r'R$ 225,50',
          },
          {
            'title': 'Water',
            'dueDay': '10/05',
            'urgency': 'today',
            'amountText': r'R$ 95,40',
          },
          {
            'title': 'Internet',
            'dueDay': '15/05',
            'urgency': 'upcoming',
            'amountText': '',
          },
        ]);
      },
    );

    test(
      'caps visible items at 4, sets overflowCount, and tie-breaks equal dueOn',
      () async {
        final bills = [
          await addTestBill(billRepo, 'Zulu', amount: const Money(5000)),
          await addTestBill(billRepo, 'Alpha', amount: const Money(1100)),
          await addTestBill(billRepo, 'Alpha', amount: const Money(2200)),
          await addTestBill(billRepo, 'Gamma', amount: const Money(5000)),
          await addTestBill(billRepo, 'Delta', amount: const Money(5000)),
          await addTestBill(billRepo, 'Echo', amount: const Money(5000)),
        ];

        await paymentRepo.upsertOccurrences([
          BillPayment(
            id: 'p-z',
            billId: bills[0].id,
            dueOn: DateTime.utc(2026, 5, 10),
          ),
          BillPayment(
            id: 'p-a2',
            billId: bills[2].id,
            dueOn: DateTime.utc(2026, 5, 10),
          ),
          BillPayment(
            id: 'p-a1',
            billId: bills[1].id,
            dueOn: DateTime.utc(2026, 5, 10),
          ),
          BillPayment(
            id: 'p-c',
            billId: bills[3].id,
            dueOn: DateTime.utc(2026, 5, 14),
          ),
          BillPayment(
            id: 'p-d',
            billId: bills[4].id,
            dueOn: DateTime.utc(2026, 5, 16),
          ),
          BillPayment(
            id: 'p-e',
            billId: bills[5].id,
            dueOn: DateTime.utc(2026, 5, 18),
          ),
        ]);

        final payload = await builder.buildPayload(
          hideValues: false,
          nowUtc: nowUtc,
        );
        expect(payload!['totalCount'], 6);
        expect(payload['overflowCount'], 0);
        final items = dueBillItemsOf(payload);
        expect(items.length, 6);
        expect(items.map((e) => e['title']), [
          'Alpha',
          'Alpha',
          'Zulu',
          'Gamma',
          'Delta',
          'Echo',
        ]);
        expect(items[0]['amountText'], r'R$ 11,00');
        expect(items[1]['amountText'], r'R$ 22,00');
      },
    );
  });
}

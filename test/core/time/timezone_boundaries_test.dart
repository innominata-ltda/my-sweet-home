import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/core/time/year_month.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment.dart';
import 'package:my_sweet_home/features/bills/domain/status_policy.dart';

class _OffsetClock extends Clock {
  const _OffsetClock({required this.utc, required this.local});

  final DateTime utc;
  final DateTime local;

  @override
  DateTime nowUtc() => utc;

  @override
  DateTime nowLocal() => local;
}

void main() {
  group('Timezone boundaries (UTC-3 and UTC+9)', () {
    test(
      'Clock.todayLocal and YearMonth.fromLocal use local date in UTC-3',
      () {
        // 2026-01-31 22:00 local (UTC-3) == 2026-02-01 01:00Z
        final clock = _OffsetClock(
          utc: DateTime.utc(2026, 2, 1, 1),
          local: DateTime(2026, 1, 31, 22),
        );
        expect(clock.todayLocal(), DateTime(2026, 1, 31));
        expect(YearMonth.fromLocal(clock).iso, '2026-01');
      },
    );

    test(
      'Clock.todayLocal and YearMonth.fromLocal use local date in UTC+9',
      () {
        // 2026-03-01 01:00 local (UTC+9) == 2026-02-28 16:00Z
        final clock = _OffsetClock(
          utc: DateTime.utc(2026, 2, 28, 16),
          local: DateTime(2026, 3, 1, 1),
        );
        expect(clock.todayLocal(), DateTime(2026, 3, 1));
        expect(YearMonth.fromLocal(clock).iso, '2026-03');
      },
    );

    test('DefaultBillStatusPolicy preserves UTC midnight date-only dueOn', () {
      final policy = DefaultBillStatusPolicy();
      final payment = BillPayment(
        id: 'p1',
        billId: 'b1',
        dueOn: DateTime.utc(2026, 5, 10),
      );
      expect(
        policy.statusOf(payment, DateTime(2026, 5, 10, 23)),
        BillStatus.pending,
      );
      expect(
        policy.statusOf(payment, DateTime(2026, 5, 11, 0, 1)),
        BillStatus.late,
      );
    });
  });
}

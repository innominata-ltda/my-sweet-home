import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/features/tasks/presentation/calendar_page.dart';

/// Composition-root stream override wiring active bill payments into the
/// tasks calendar without coupling `tasks` presentation to Drift tables.
Stream<List<CalendarBill>> watchAppCalendarBills(Ref ref, DateTime monthDate) {
  final db = ref.watch(databaseProvider);
  final startOfMonth = DateTime.utc(
    monthDate.year,
    monthDate.month,
  ).toIso8601String().substring(0, 10);
  final endOfMonth = DateTime.utc(monthDate.year, monthDate.month + 1)
      .subtract(const Duration(milliseconds: 1))
      .toIso8601String()
      .substring(0, 10);
  final nextMonth = DateTime.utc(
    monthDate.year,
    monthDate.month + 1,
  ).toIso8601String().substring(0, 10);

  final query = db.select(db.billPayments).join([
    innerJoin(db.bills, db.bills.id.equalsExp(db.billPayments.billId)),
  ]);
  query.where(
    db.bills.isActive.equals(true) &
        db.billPayments.dueOn.isBiggerOrEqualValue(startOfMonth) &
        (db.billPayments.dueOn.isSmallerOrEqualValue(endOfMonth) |
            db.billPayments.dueOn.isSmallerThanValue(nextMonth)),
  );

  return query.watch().map((rows) {
    return rows.map((row) {
      final b = row.readTable(db.bills);
      final p = row.readTable(db.billPayments);
      return CalendarBill(
        id: b.id,
        title: b.title,
        amountCents: b.amountCents,
        dueOn: DateTime.parse(p.dueOn),
        paidOn: p.paidOn != null ? DateTime.tryParse(p.paidOn!) : null,
      );
    }).toList();
  });
}

/// Extension-point provider override list for calendar bills.
final calendarBillsDiOverrides = [
  calendarBillsProvider.overrideWith(watchAppCalendarBills),
];

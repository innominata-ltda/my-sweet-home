import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/features/expenses/data/repositories/fake_expense_repository.dart';
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';
import 'package:my_sweet_home/features/expenses/domain/models/expense.dart';
import 'package:my_sweet_home/features/expenses/domain/models/year_month.dart';

import '../../../fakes/fake_clock.dart';

void main() {
  group('FakeExpenseRepository.ofMonth', () {
    late FakeClock clock;
    late FakeExpenseRepository repository;

    setUp(() {
      clock = FakeClock(DateTime.utc(2026, 12, 1, 23, 55));
      repository = FakeExpenseRepository(clock);
    });

    test('includes UTC month start/end and excludes adjacent months', () async {
      await repository.add(
        NewExpense(
          amount: const Money(1000),
          occurredOn: DateTime.utc(2026, 11, 30, 23, 59, 59),
          description: 'Nov last second',
        ),
      );
      await repository.add(
        NewExpense(
          amount: const Money(2000),
          occurredOn: DateTime.utc(2026, 12, 1),
          description: 'Dec start UTC',
        ),
      );
      await repository.add(
        NewExpense(
          amount: const Money(3000),
          occurredOn: DateTime.utc(2026, 12, 31, 23, 59, 59),
          description: 'Dec end UTC',
        ),
      );
      await repository.add(
        NewExpense(
          amount: const Money(4000),
          occurredOn: DateTime.utc(2027, 1, 1),
          description: 'Jan start UTC',
        ),
      );

      final result = await repository.ofMonth(const YearMonth('2026-12'));
      result.fold((list) {
        expect(list.map((e) => e.description), <String>[
          'Dec end UTC',
          'Dec start UTC',
        ]);
      }, (err) => fail('Expected Ok but got $err'));
    });

    test('excludes soft-deleted expenses and filters by category', () async {
      const catMarket = CategoryId('cat_market');
      const catTransport = CategoryId('cat_transport');

      await repository.add(
        NewExpense(
          amount: const Money(1500),
          occurredOn: DateTime.utc(2026, 12, 5),
          description: 'Market',
          categoryId: catMarket,
        ),
      );
      final removedRes = await repository.add(
        NewExpense(
          amount: const Money(2500),
          occurredOn: DateTime.utc(2026, 12, 6),
          description: 'Removed Market',
          categoryId: catMarket,
        ),
      );
      await repository.add(
        NewExpense(
          amount: const Money(3500),
          occurredOn: DateTime.utc(2026, 12, 7),
          description: 'Transport',
          categoryId: catTransport,
        ),
      );

      final removedId = removedRes.fold((e) => e.id, (err) => fail('$err'));
      await repository.remove(removedId);

      final allDec = await repository.ofMonth(const YearMonth('2026-12'));
      allDec.fold(
        (list) => expect(list.map((e) => e.description), <String>[
          'Transport',
          'Market',
        ]),
        (err) => fail('$err'),
      );

      final marketDec = await repository.ofMonth(
        const YearMonth('2026-12'),
        category: catMarket,
      );
      marketDec.fold(
        (list) => expect(list.map((e) => e.description), <String>['Market']),
        (err) => fail('$err'),
      );
    });
  });
}

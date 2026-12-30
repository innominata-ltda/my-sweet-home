import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/time/year_month.dart';
import 'package:my_sweet_home/features/expenses/domain/models/budget.dart';
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';
import 'package:my_sweet_home/features/extras/domain/models/savings_goal.dart';
import 'package:my_sweet_home/features/prices/domain/price_alert/price_alert.dart';
import 'package:my_sweet_home/features/prices/domain/store/cnpj.dart';
import 'package:my_sweet_home/features/prices/domain/store/store.dart';
import 'package:my_sweet_home/features/products/domain/product.dart'
    hide CategoryId;
import 'package:my_sweet_home/features/shopping/domain/models/shopping_item.dart';
import 'package:my_sweet_home/features/stock/domain/stock_item.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart';

void main() {
  final now = DateTime.utc(2026, 12, 30);

  test('Store.copyWith clears nullable fields', () {
    final store = Store(
      id: 's1',
      name: 'Market',
      cnpj: Cnpj.create('11222333000181').valueOrNull,
      address: 'Main St',
      latitude: -23.5,
      longitude: -46.6,
      createdAt: now,
      updatedAt: now,
    );
    final cleared = store.copyWith(
      clearCnpj: true,
      clearAddress: true,
      clearLatitude: true,
      clearLongitude: true,
    );
    expect(cleared.cnpj, isNull);
    expect(cleared.address, isNull);
    expect(cleared.latitude, isNull);
    expect(cleared.longitude, isNull);
  });

  test(
    'StockItem.copyWith clears nullable fields and checks timestamps in ==',
    () {
      final item = StockItem(
        id: 'st1',
        productId: 'p1',
        quantity: const Quantity(1000, Unit.un),
        lowStockThreshold: const Quantity(500, Unit.un),
        lastRestockedAt: now,
        createdAt: now,
        updatedAt: now,
      );
      final cleared = item.copyWith(
        clearLowStockThreshold: true,
        clearLastRestockedAt: true,
      );
      expect(cleared.lowStockThreshold, isNull);
      expect(cleared.lastRestockedAt, isNull);
      expect(
        item,
        isNot(
          equals(item.copyWith(updatedAt: now.add(const Duration(days: 1)))),
        ),
      );
    },
  );

  test('ShoppingItem.copyWith clears parsedQuantity and productId', () {
    const item = ShoppingItem(
      id: 'i1',
      rawText: '2 kg rice',
      parsedName: 'rice',
      parsedQuantity: Quantity(2000, Unit.kg),
      productId: 'p1',
    );
    final cleared = item.copyWith(
      clearParsedQuantity: true,
      clearProductId: true,
    );
    expect(cleared.parsedQuantity, isNull);
    expect(cleared.productId, isNull);
  });

  test('Task.copyWith clears nullable fields and satisfies value equality', () {
    final task = Task(
      id: 't1',
      title: 'Clean',
      notes: 'Note',
      dueAt: now,
      allDay: true,
      isCompleted: false,
      syncState: SyncState.synced,
      createdAt: now,
      updatedAt: now,
    );
    final cleared = task.copyWith(clearNotes: true, clearDueAt: true);
    expect(cleared.notes, isNull);
    expect(cleared.dueAt, isNull);
    expect(task, equals(task.copyWith()));
    expect(task.hashCode, equals(task.copyWith().hashCode));
    expect(task, isNot(equals(cleared)));
  });

  test(
    'Product, SavingsGoal, Budget and PriceAlert satisfy equality contract',
    () {
      final p1 = Product(
        id: 'p1',
        canonicalName: 'Milk',
        categoryId: 'cat_food',
        defaultUnit: Unit.l,
        createdAt: now,
        updatedAt: now,
      );
      final p2 = Product(
        id: 'p1',
        canonicalName: 'Milk',
        categoryId: 'cat_food',
        defaultUnit: Unit.l,
        createdAt: now,
        updatedAt: now,
      );
      expect(p1, equals(p2));
      expect(p1.hashCode, equals(p2.hashCode));

      const g1 = SavingsGoal(month: YearMonth('2026-12'), target: Money(50000));
      const g2 = SavingsGoal(month: YearMonth('2026-12'), target: Money(50000));
      expect(g1, equals(g2));
      expect(g1.hashCode, equals(g2.hashCode));

      const b1 = Budget(
        id: 'b1',
        month: YearMonth('2026-12'),
        category: CategoryId('cat_food'),
        limit: Money(100000),
      );
      const b2 = Budget(
        id: 'b1',
        month: YearMonth('2026-12'),
        category: CategoryId('cat_food'),
        limit: Money(100000),
      );
      expect(b1, equals(b2));
      expect(b1.hashCode, equals(b2.hashCode));

      const a1 = PriceAlert(
        productId: 'p1',
        observedPrice: Money(1200),
        averagePrice: Money(1000),
        percentageChange: 20.0,
        direction: PriceDirection.up,
        windowDays: 30,
        thresholdPercent: 15.0,
      );
      const a2 = PriceAlert(
        productId: 'p1',
        observedPrice: Money(1200),
        averagePrice: Money(1000),
        percentageChange: 20.0005,
        direction: PriceDirection.up,
        windowDays: 30,
        thresholdPercent: 15.0,
      );
      expect(a1, isNot(equals(a2)));
    },
  );
}

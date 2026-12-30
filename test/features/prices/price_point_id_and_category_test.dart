import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/data/database/database.dart'
    hide Purchase, PurchaseItem, PricePoint;
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';
import 'package:my_sweet_home/features/prices/data/price_point/sqlite_price_point_repository.dart';
import 'package:my_sweet_home/features/prices/data/purchase/sqlite_purchase_repository.dart';
import 'package:my_sweet_home/features/prices/data/store/sqlite_store_repository.dart';
import 'package:my_sweet_home/features/prices/domain/price_point/price_point.dart';
import 'package:my_sweet_home/features/prices/domain/purchase/purchase.dart';
import 'package:my_sweet_home/features/prices/domain/purchase/purchase_item.dart';
import 'package:my_sweet_home/features/prices/domain/store/store.dart'
    as domain;
import 'package:my_sweet_home/features/prices/domain/usecases/convert_purchase_to_expense_use_case.dart';
import 'package:my_sweet_home/features/prices/domain/usecases/save_purchase_usecase.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_expense_repository.dart';

void main() {
  test(
    'SavePurchaseUseCase uses unified deterministic ID and purchaseItemId',
    () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      await db
          .into(db.stores)
          .insert(StoresCompanion.insert(id: 'store-1', name: 'Market'));
      await db
          .into(db.products)
          .insert(
            ProductsCompanion.insert(
              id: 'prod-1',
              canonicalName: 'Rice',
              defaultUnit: 'kg',
            ),
          );

      final purchaseRepo = SqlitePurchaseRepository(
        db,
        FakeClock(DateTime.utc(2026, 12, 30)),
      );
      final pricePointRepo = SqlitePricePointRepository(db);
      final useCase = SavePurchaseUseCase(
        purchaseRepository: purchaseRepo,
        pricePointRepository: pricePointRepo,
      );
      final purchase = Purchase(
        id: 'pur-1',
        storeId: 'store-1',
        date: DateTime.utc(2026, 12, 30),
        items: const [
          PurchaseItem(
            id: 'item-1',
            productId: 'prod-1',
            rawDescription: 'Rice',
            quantity: Quantity(1000, Unit.kg),
            unitPrice: Money(600),
            totalPrice: Money(600),
          ),
        ],
        totalAmount: const Money(600),
        discountAmount: Money.zero,
      );

      final res = await useCase(purchase);
      expect(res.isOk, isTrue, reason: res.failureOrNull?.toString());

      final rows = await db.select(db.pricePoints).get();
      expect(rows, hasLength(1));
      expect(rows.single.id, PricePoint.deterministicId('pur-1', 'item-1'));
      expect(rows.single.id, 'pp_pur-1_item-1');
      expect(rows.single.purchaseItemId, 'item-1');
    },
  );

  test('ConvertPurchaseToExpenseUseCase uses cat_food by default instead of cat_market', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final clock = FakeClock(DateTime.utc(2026, 12, 30));
    await db
        .into(db.categories)
        .insert(
          CategoriesCompanion.insert(
            id: 'cat_food',
            name: 'Food',
            kind: 'expense',
            iconKey: 'catFood',
          ),
        );
    final storeRepo = SqliteStoreRepository(db);
    await storeRepo.save(
      domain.Store(
        id: 'store-1',
        name: 'Local Market',
        createdAt: clock.nowUtc(),
        updatedAt: clock.nowUtc(),
      ),
    );
    final expenseRepo = FakeExpenseRepository(clock);
    final purchaseRepo = SqlitePurchaseRepository(
      db,
      FakeClock(DateTime.utc(2026, 12, 30)),
    );
    final purchase = Purchase(
      id: 'pur-2',
      storeId: 'store-1',
      date: clock.nowUtc(),
      items: const [],
      totalAmount: const Money(2500),
      discountAmount: Money.zero,
    );
    await purchaseRepo.save(purchase);

    final useCase = ConvertPurchaseToExpenseUseCase(expenseRepo, storeRepo);
    final res = await useCase(purchase);
    expect(res.isOk, isTrue, reason: res.failureOrNull?.toString());
    expect(res.valueOrNull!.categoryId, const CategoryId('cat_food'));
  });
}

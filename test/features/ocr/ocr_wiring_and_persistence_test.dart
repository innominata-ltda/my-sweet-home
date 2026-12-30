import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/data/database/database.dart' hide Product;
import 'package:my_sweet_home/features/ocr/data/sqlite_save_receipt_use_case.dart';
import 'package:my_sweet_home/features/ocr/domain/models/receipt_draft.dart';
import 'package:my_sweet_home/features/ocr/domain/models/receipt_item_draft.dart';
import 'package:my_sweet_home/features/ocr/domain/receipt_item_matcher.dart';
import 'package:my_sweet_home/features/ocr/domain/save_receipt_use_case.dart';
import 'package:my_sweet_home/features/products/domain/matcher.dart';
import 'package:my_sweet_home/features/products/domain/product.dart';

import '../../fakes/fake_clock.dart';

void main() {
  test('ReceiptItemMatcher clears stale match on NoMatch', () {
    final now = DateTime.utc(2026, 12, 30);
    final oldProduct = Product(
      id: 'old-prod',
      canonicalName: 'Old Milk',
      categoryId: 'cat_food',
      defaultUnit: Unit.l,
      createdAt: now,
      updatedAt: now,
    );
    final staleMatch = ProductMatch(
      product: oldProduct,
      origin: const ExactUserAlias(),
      score: 1.0,
    );
    final item = ReceiptItemDraft(
      rawDescription: 'Completely Unknown Item XYZ',
      quantity: const Quantity(1000, Unit.un),
      unitPrice: const Money(500),
      totalPrice: const Money(500),
      confidence: 0.9,
      match: staleMatch,
    );
    final index = ProductIndex(
      products: [
        Product(
          id: 'p1',
          canonicalName: 'Coffee',
          categoryId: 'cat_food',
          defaultUnit: Unit.g,
          createdAt: now,
          updatedAt: now,
        ),
      ],
      aliases: const [],
      denials: const [],
    );

    final matched = const ReceiptItemMatcher().matchItem(item, index);
    expect(matched.match, isNull);
  });

  test('SqliteSaveReceiptUseCase persists store address, expense updatedAt and receiptImagePath', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final clock = FakeClock(DateTime.utc(2026, 12, 30, 12, 0));
    final useCase = SqliteSaveReceiptUseCase(db, clock: clock);

    final draft = ReceiptDraft(
      store: const StoreDraft(name: 'Corner Market', address: '123 Main St'),
      purchasedAt: DateTime.utc(2026, 12, 30, 10, 0),
      items: [
        ReceiptItemDraft(
          rawDescription: 'Bread',
          quantity: const Quantity(1000, Unit.un),
          unitPrice: const Money(800),
          totalPrice: const Money(800),
          confidence: 0.9,
        ),
      ],
      total: const Money(800),
      confidence: 0.9,
    );

    final res = await useCase(
      draft,
      const SaveOptions(receiptImagePath: '/tmp/receipt_1.jpg'),
    );
    expect(res.isOk, isTrue, reason: res.failureOrNull?.toString());

    final store = (await db.select(db.stores).get()).single;
    expect(store.address, '123 Main St');

    final purchase = (await db.select(db.purchases).get()).single;
    expect(purchase.receiptImagePath, '/tmp/receipt_1.jpg');

    final expense = (await db.select(db.expenses).get()).single;
    expect(expense.updatedAt, clock.nowUtc().toIso8601String());
  });
}

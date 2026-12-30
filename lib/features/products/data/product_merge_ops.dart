import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:my_sweet_home/core/id/id_generator.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/text/normalizer.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/data/database/database.dart' hide Product;
import 'package:my_sweet_home/features/products/domain/matcher.dart';
import 'package:my_sweet_home/features/products/domain/product.dart';

Future<Result<MergeReceipt, Failure>> mergeProducts(
  AppDatabase db,
  IdGenerator idGen,
  Clock clock, {
  required ProductId from,
  required ProductId into,
}) async {
  try {
    return await db.transaction(() async {
      final now = clock.nowUtc().toIso8601String();

      // 1. Get migrated IDs to save in receipt
      final aliasRows = await (db.select(
        db.productAliases,
      )..where((tbl) => tbl.productId.equals(from))).get();
      final aliasIds = aliasRows.map((e) => e.id).toList();

      final purchaseItemRows = await (db.select(
        db.purchaseItems,
      )..where((tbl) => tbl.productId.equals(from))).get();
      final purchaseItemIds = purchaseItemRows.map((e) => e.id).toList();

      final pricePointRows = await (db.select(
        db.pricePoints,
      )..where((tbl) => tbl.productId.equals(from))).get();
      final pricePointIds = pricePointRows.map((e) => e.id).toList();

      final recipeIngredientRows = await (db.select(
        db.recipeIngredients,
      )..where((tbl) => tbl.productId.equals(from))).get();
      final recipeIngredientIds = recipeIngredientRows
          .map((e) => e.id)
          .toList();

      final shoppingItemRows = await (db.select(
        db.shoppingItems,
      )..where((tbl) => tbl.productId.equals(from))).get();
      final shoppingItemIds = shoppingItemRows.map((e) => e.id).toList();

      // 2. Update references to new product
      if (aliasIds.isNotEmpty) {
        await (db.update(db.productAliases)
              ..where((tbl) => tbl.productId.equals(from)))
            .write(ProductAliasesCompanion(productId: Value(into)));
      }
      if (purchaseItemIds.isNotEmpty) {
        await (db.update(db.purchaseItems)
              ..where((tbl) => tbl.productId.equals(from)))
            .write(PurchaseItemsCompanion(productId: Value(into)));
      }
      if (pricePointIds.isNotEmpty) {
        await (db.update(db.pricePoints)
              ..where((tbl) => tbl.productId.equals(from)))
            .write(PricePointsCompanion(productId: Value(into)));
      }
      if (recipeIngredientIds.isNotEmpty) {
        await (db.update(db.recipeIngredients)
              ..where((tbl) => tbl.productId.equals(from)))
            .write(RecipeIngredientsCompanion(productId: Value(into)));
      }
      if (shoppingItemIds.isNotEmpty) {
        await (db.update(db.shoppingItems)
              ..where((tbl) => tbl.productId.equals(from)))
            .write(ShoppingItemsCompanion(productId: Value(into)));
      }

      // 3. Archive the loser and touch winner
      await (db.update(db.products)..where((tbl) => tbl.id.equals(from))).write(
        ProductsCompanion(isArchived: const Value(true), updatedAt: Value(now)),
      );
      await (db.update(db.products)..where((tbl) => tbl.id.equals(into))).write(
        ProductsCompanion(updatedAt: Value(now)),
      );

      // 4. Save receipt in Settings
      final receiptId = idGen.newId();
      final receiptData = {
        'from': from,
        'into': into,
        'aliases': aliasIds,
        'purchaseItems': purchaseItemIds,
        'pricePoints': pricePointIds,
        'recipeIngredients': recipeIngredientIds,
        'shoppingItems': shoppingItemIds,
        'timestamp': now,
      };

      // Needed import dart:convert for jsonEncode, we'll import it at the top or assume it's in core
      // Since we cannot easily add import without replacing top, we'll just use jsonEncode if dart:convert is imported, else we'll need to add it.
      // Let's add the import.
      await db
          .into(db.settings)
          .insert(
            SettingsCompanion(
              key: Value('merge_receipt_$receiptId'),
              value: Value(jsonEncode(receiptData)),
              updatedAt: Value(now),
            ),
          );

      return Ok(
        MergeReceipt(
          id: receiptId,
          mergedProductId: into,
          archivedProductId: from,
        ),
      );
    });
  } catch (e) {
    return Err(StorageFailure(detail: 'Erro ao mesclar produtos', cause: e));
  }
}

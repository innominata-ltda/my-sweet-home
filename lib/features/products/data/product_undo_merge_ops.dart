import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/data/database/database.dart' hide Product;
import 'package:my_sweet_home/features/products/domain/product.dart';

Future<Result<void, Failure>> undoProductMerge(
  AppDatabase db,
  Clock clock,
  MergeReceiptId id,
) async {
  try {
    return await db.transaction(() async {
      final setting = await (db.select(
        db.settings,
      )..where((tbl) => tbl.key.equals('merge_receipt_$id'))).getSingleOrNull();
      if (setting == null) {
        return const Err(
          NotFoundFailure(what: 'Recibo de mesclagem não encontrado'),
        );
      }

      final data = jsonDecode(setting.value) as Map<String, dynamic>;
      final String from = data['from'] as String;
      final List<String> aliasIds =
          (data['aliases'] as List<dynamic>?)?.cast<String>() ?? [];
      final List<String> purchaseItemIds =
          (data['purchaseItems'] as List<dynamic>?)?.cast<String>() ?? [];
      final List<String> pricePointIds =
          (data['pricePoints'] as List<dynamic>?)?.cast<String>() ?? [];
      final List<String> recipeIngredientIds =
          (data['recipeIngredients'] as List<dynamic>?)?.cast<String>() ?? [];
      final List<String> shoppingItemIds =
          (data['shoppingItems'] as List<dynamic>?)?.cast<String>() ?? [];
      final List<String> stockItemIds =
          (data['stockItems'] as List<dynamic>?)?.cast<String>() ?? [];
      final List<String> productDenialIds =
          (data['productDenials'] as List<dynamic>?)?.cast<String>() ?? [];

      if (aliasIds.isNotEmpty) {
        await (db.update(db.productAliases)
              ..where((tbl) => tbl.id.isIn(aliasIds)))
            .write(ProductAliasesCompanion(productId: Value(from)));
      }
      if (purchaseItemIds.isNotEmpty) {
        await (db.update(db.purchaseItems)
              ..where((tbl) => tbl.id.isIn(purchaseItemIds)))
            .write(PurchaseItemsCompanion(productId: Value(from)));
      }
      if (pricePointIds.isNotEmpty) {
        await (db.update(db.pricePoints)
              ..where((tbl) => tbl.id.isIn(pricePointIds)))
            .write(PricePointsCompanion(productId: Value(from)));
      }
      if (recipeIngredientIds.isNotEmpty) {
        await (db.update(db.recipeIngredients)
              ..where((tbl) => tbl.id.isIn(recipeIngredientIds)))
            .write(RecipeIngredientsCompanion(productId: Value(from)));
      }
      if (shoppingItemIds.isNotEmpty) {
        await (db.update(db.shoppingItems)
              ..where((tbl) => tbl.id.isIn(shoppingItemIds)))
            .write(ShoppingItemsCompanion(productId: Value(from)));
      }
      if (stockItemIds.isNotEmpty) {
        await (db.update(db.stockItems)
              ..where((tbl) => tbl.id.isIn(stockItemIds)))
            .write(StockItemsCompanion(productId: Value(from)));
      }
      if (productDenialIds.isNotEmpty) {
        await (db.update(db.productDenials)
              ..where((tbl) => tbl.id.isIn(productDenialIds)))
            .write(ProductDenialsCompanion(productId: Value(from)));
      }

      final now = clock.nowUtc().toIso8601String();
      // Unarchive loser
      await (db.update(db.products)..where((tbl) => tbl.id.equals(from))).write(
        ProductsCompanion(
          isArchived: const Value(false),
          updatedAt: Value(now),
        ),
      );
      // Touch winner
      final String into = data['into'] as String;
      await (db.update(db.products)..where((tbl) => tbl.id.equals(into))).write(
        ProductsCompanion(updatedAt: Value(now)),
      );

      // Remove receipt
      await (db.delete(
        db.settings,
      )..where((tbl) => tbl.key.equals('merge_receipt_$id'))).go();

      return const Ok(null);
    });
  } catch (e) {
    return Err(StorageFailure(detail: 'Erro ao desfazer mesclagem', cause: e));
  }
}

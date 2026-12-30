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

Future<Result<Product, Failure>> separateProductAlias(
  AppDatabase db,
  IdGenerator idGen,
  Clock clock,
  Future<Product?> Function(String id) getProduct,
  String aliasId,
) async {
  try {
    return await db.transaction(() async {
      final aliasRow = await (db.select(
        db.productAliases,
      )..where((tbl) => tbl.id.equals(aliasId))).getSingleOrNull();
      if (aliasRow == null) {
        return const Err(NotFoundFailure(what: 'Apelido não encontrado.'));
      }

      final productRow = await (db.select(
        db.products,
      )..where((tbl) => tbl.id.equals(aliasRow.productId))).getSingleOrNull();
      if (productRow == null) {
        return const Err(NotFoundFailure(what: 'Produto não encontrado.'));
      }

      final canonicalNorm = normalizeProductName(productRow.canonicalName);
      if (canonicalNorm == aliasRow.normalizedAlias) {
        return const Err(
          ValidationFailure(
            fields: {
              'alias': 'Defina outro apelido como nome padrão antes de separar este item.',
            },
          ),
        );
      }

      final now = clock.nowUtc().toIso8601String();
      final newProductId = idGen.newId();

      // 1. Create new independent product inheriting category and default unit
      await db
          .into(db.products)
          .insert(
            ProductsCompanion(
              id: Value(newProductId),
              canonicalName: Value(aliasRow.alias),
              categoryId: Value(productRow.categoryId),
              defaultUnit: Value(productRow.defaultUnit),
              packageSizeMilli: Value(productRow.packageSizeMilli),
              isArchived: const Value(false),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );

      // 2. Migrar o apelido para ser o apelido principal do novo produto
      await (db.update(
        db.productAliases,
      )..where((tbl) => tbl.id.equals(aliasId))).write(
        ProductAliasesCompanion(
          productId: Value(newProductId),
          source: Value(AliasSource.user.name),
        ),
      );

      // 3. Register negation in original product (RN-028, RN-036)
      final existingDenial =
          await (db.select(db.productDenials)
                ..where((tbl) => tbl.productId.equals(productRow.id))
                ..where(
                  (tbl) => tbl.normalizedText.equals(aliasRow.normalizedAlias),
                ))
              .getSingleOrNull();
      if (existingDenial == null) {
        await db
            .into(db.productDenials)
            .insert(
              ProductDenialsCompanion(
                id: Value(idGen.newId()),
                productId: Value(productRow.id),
                rawText: Value(aliasRow.alias),
                normalizedText: Value(aliasRow.normalizedAlias),
                createdAt: Value(now),
              ),
            );
      }

      // 4. Migrar purchase_items e price_points correspondentes a este apelido
      final aliasTokens = aliasRow.normalizedAlias
          .split(' ')
          .where((t) => t.isNotEmpty)
          .toList();
      final items = await (db.select(
        db.purchaseItems,
      )..where((tbl) => tbl.productId.equals(productRow.id))).get();

      final migratedItemIds = <String>[];
      for (final item in items) {
        final itemNorm = normalizeProductName(item.rawDescription);
        if (itemNorm.isEmpty || itemNorm == canonicalNorm) continue;
        final matchesAlias =
            itemNorm == aliasRow.normalizedAlias ||
            (aliasTokens.isNotEmpty &&
                aliasTokens.every(
                  (token) => itemNorm.split(' ').contains(token),
                ));
        if (matchesAlias) {
          migratedItemIds.add(item.id);
        }
      }

      if (migratedItemIds.isNotEmpty) {
        await (db.update(db.purchaseItems)
              ..where((tbl) => tbl.id.isIn(migratedItemIds)))
            .write(PurchaseItemsCompanion(productId: Value(newProductId)));

        await (db.update(db.pricePoints)
              ..where((tbl) => tbl.purchaseItemId.isIn(migratedItemIds)))
            .write(PricePointsCompanion(productId: Value(newProductId)));
      }

      await (db.update(db.products)
            ..where((tbl) => tbl.id.equals(productRow.id)))
          .write(ProductsCompanion(updatedAt: Value(now)));

      final created = await getProduct(newProductId);
      if (created == null) {
        return const Err(NotFoundFailure(what: 'Novo produto não encontrado.'));
      }
      return Ok(created);
    });
  } catch (e) {
    return Err(
      StorageFailure(
        detail: 'Erro ao separar apelido em novo produto',
        cause: e,
      ),
    );
  }
}

Future<Result<void, Failure>> removeProductAlias(
  AppDatabase db,
  Clock clock,
  String aliasId,
) async {
  try {
    return await db.transaction(() async {
      final aliasRow = await (db.select(
        db.productAliases,
      )..where((tbl) => tbl.id.equals(aliasId))).getSingleOrNull();
      if (aliasRow == null) return const Ok(null);

      final productRow = await (db.select(
        db.products,
      )..where((tbl) => tbl.id.equals(aliasRow.productId))).getSingleOrNull();
      if (productRow != null) {
        if (normalizeProductName(productRow.canonicalName) ==
            aliasRow.normalizedAlias) {
          return const Err(
            ValidationFailure(
              fields: {
                'alias':
                    'Não é possível remover o apelido principal do produto.',
              },
            ),
          );
        }

        final now = clock.nowUtc().toIso8601String();
        await (db.update(db.products)
              ..where((tbl) => tbl.id.equals(productRow.id)))
            .write(ProductsCompanion(updatedAt: Value(now)));
      }

      await (db.delete(
        db.productAliases,
      )..where((tbl) => tbl.id.equals(aliasId))).go();
      return const Ok(null);
    });
  } catch (e) {
    return Err(StorageFailure(detail: 'Erro ao remover apelido', cause: e));
  }
}

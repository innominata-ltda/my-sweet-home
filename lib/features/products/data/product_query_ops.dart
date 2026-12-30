import 'package:drift/drift.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/text/normalizer.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/data/database/database.dart' hide Product;
import 'package:my_sweet_home/features/products/domain/matcher.dart';
import 'package:my_sweet_home/features/products/domain/product.dart';

Future<Result<List<Product>, Failure>> searchProducts(
  AppDatabase db,
  Clock clock,
  String query, {
  int limit = 50,
}) async {
  final normalizedQuery = normalizeProductName(query);
  if (normalizedQuery.isEmpty) {
    try {
      final effectiveLimit = limit == 50 ? 500 : limit;
      final q = db.select(db.products)
        ..where((tbl) => tbl.isArchived.equals(false))
        ..limit(effectiveLimit);

      final rows = await q.get();

      final products = rows
          .map(
            (row) => Product(
              id: row.id,
              canonicalName: row.canonicalName,
              categoryId: row.categoryId ?? '',
              defaultUnit: Unit.values.firstWhere(
                (u) => u.name == row.defaultUnit,
              ),
              packageSizeMilli: row.packageSizeMilli,
              isArchived: row.isArchived,
              createdAt: row.createdAt != null
                  ? DateTime.parse(row.createdAt!)
                  : clock.nowUtc(),
              updatedAt: row.updatedAt != null
                  ? DateTime.parse(row.updatedAt!)
                  : clock.nowUtc(),
            ),
          )
          .toList();

      return Ok(products);
    } catch (e) {
      return Err(StorageFailure(detail: 'Erro na busca de produtos', cause: e));
    }
  }

  try {
    final searchPattern = '%$normalizedQuery%';

    final matchingProductIds = db.selectOnly(db.productAliases)
      ..addColumns([db.productAliases.productId])
      ..where(db.productAliases.normalizedAlias.like(searchPattern));

    final q = db.select(db.products)
      ..where((tbl) => tbl.id.isInQuery(matchingProductIds))
      ..where((tbl) => tbl.isArchived.equals(false))
      ..limit(limit);

    final rows = await q.get();

    final products = rows
        .map(
          (row) => Product(
            id: row.id,
            canonicalName: row.canonicalName,
            categoryId: row.categoryId ?? '',
            defaultUnit: Unit.values.firstWhere(
              (u) => u.name == row.defaultUnit,
            ),
            packageSizeMilli: row.packageSizeMilli,
            isArchived: row.isArchived,
            createdAt: row.createdAt != null
                ? DateTime.parse(row.createdAt!)
                : clock.nowUtc(),
            updatedAt: row.updatedAt != null
                ? DateTime.parse(row.updatedAt!)
                : clock.nowUtc(),
          ),
        )
        .toList();

    return Ok(products);
  } catch (e) {
    return Err(StorageFailure(detail: 'Erro na busca de produtos', cause: e));
  }
}

Future<Result<ProductIndex, Failure>> buildProductIndex(
  AppDatabase db,
  Clock clock,
) async {
  try {
    final productRows = await (db.select(
      db.products,
    )..where((tbl) => tbl.isArchived.equals(false))).get();
    final activeProductIds = productRows.map((row) => row.id).toSet();
    final aliasRows = activeProductIds.isEmpty
        ? const <ProductAliase>[]
        : await (db.select(
            db.productAliases,
          )..where((tbl) => tbl.productId.isIn(activeProductIds))).get();
    final denialRows = activeProductIds.isEmpty
        ? const <ProductDenial>[]
        : await (db.select(
            db.productDenials,
          )..where((tbl) => tbl.productId.isIn(activeProductIds))).get();

    final products = productRows
        .map(
          (row) => Product(
            id: row.id,
            canonicalName: row.canonicalName,
            categoryId: row.categoryId ?? '',
            defaultUnit: Unit.values.firstWhere(
              (u) => u.name == row.defaultUnit,
            ),
            packageSizeMilli: row.packageSizeMilli,
            isArchived: row.isArchived,
            createdAt: row.createdAt != null
                ? DateTime.parse(row.createdAt!)
                : clock.nowUtc(),
            updatedAt: row.updatedAt != null
                ? DateTime.parse(row.updatedAt!)
                : clock.nowUtc(),
          ),
        )
        .toList();

    final aliases = aliasRows
        .map(
          (row) => ProductAlias(
            id: row.id,
            productId: row.productId,
            alias: row.alias,
            normalizedAlias: row.normalizedAlias,
            source: AliasSource.values.firstWhere((s) => s.name == row.source),
            createdAt: row.createdAt != null
                ? DateTime.parse(row.createdAt!)
                : clock.nowUtc(),
          ),
        )
        .toList();

    final denials = denialRows
        .map(
          (row) => DeniedPair(rawText: row.rawText, productId: row.productId),
        )
        .toList();

    return Ok(
      ProductIndex(products: products, aliases: aliases, denials: denials),
    );
  } catch (e) {
    return Err(
      StorageFailure(detail: 'Erro ao construir índice de produtos', cause: e),
    );
  }
}

Future<Result<bool, Failure>> productHasHistory(
  AppDatabase db,
  ProductId id,
) async {
  try {
    final purchaseRows =
        await (db.select(db.purchaseItems).join([
              leftOuterJoin(
                db.purchases,
                db.purchases.id.equalsExp(db.purchaseItems.purchaseId),
              ),
            ])..where(
              db.purchaseItems.productId.equals(id) &
                  (db.purchases.id.isNull() | db.purchases.deletedAt.isNull()),
            ))
            .get();
    if (purchaseRows.isNotEmpty) return const Ok(true);

    final priceCount = await (db.select(
      db.pricePoints,
    )..where((tbl) => tbl.productId.equals(id))).get().then((r) => r.length);
    if (priceCount > 0) return const Ok(true);

    final recipeCount = await (db.select(
      db.recipeIngredients,
    )..where((tbl) => tbl.productId.equals(id))).get().then((r) => r.length);
    if (recipeCount > 0) return const Ok(true);

    final shoppingCount = await (db.select(
      db.shoppingItems,
    )..where((tbl) => tbl.productId.equals(id))).get().then((r) => r.length);
    if (shoppingCount > 0) return const Ok(true);

    final stockCount = await (db.select(
      db.stockItems,
    )..where((tbl) => tbl.productId.equals(id))).get().then((r) => r.length);
    if (stockCount > 0) return const Ok(true);

    final denialCount = await (db.select(
      db.productDenials,
    )..where((tbl) => tbl.productId.equals(id))).get().then((r) => r.length);
    if (denialCount > 0) return const Ok(true);

    return const Ok(false);
  } catch (e) {
    return Err(
      StorageFailure(
        detail: 'Erro ao verificar histÃ³rico do produto',
        cause: e,
      ),
    );
  }
}

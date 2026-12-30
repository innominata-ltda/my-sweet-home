library;

import 'package:drift/drift.dart';
import 'package:my_sweet_home/core/id/id_generator.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/text/normalizer.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/data/database/database.dart' hide Product;
import 'package:my_sweet_home/features/products/domain/matcher.dart';
import 'package:my_sweet_home/features/products/domain/product.dart';
import 'package:my_sweet_home/features/products/domain/product_repository.dart';

import 'package:my_sweet_home/features/products/data/product_merge_ops.dart';
import 'package:my_sweet_home/features/products/data/product_query_ops.dart';
import 'package:my_sweet_home/features/products/data/product_separate_alias_ops.dart';
import 'package:my_sweet_home/features/products/data/product_undo_merge_ops.dart';

class ProductDao implements ProductRepository {
  const ProductDao(this._db, this._idGen, this._clock);

  final AppDatabase _db;
  final IdGenerator _idGen;
  final Clock _clock;

  @override
  Future<Result<Product, Failure>> create(NewProduct p) async {
    final normalized = normalizeProductName(p.canonicalName);
    if (normalized.isEmpty) {
      return const Err(
        ValidationFailure(
          fields: {'canonicalName': 'Nome não pode ser vazio.'},
        ),
      );
    }

    try {
      return await _db.transaction(() async {
        // Check if product with same normalized name already exists (as alias or canonical name)
        // RN-020: "Two products MUST NOT have the same normalized canonical name."
        // RN-022: "A single normalized alias MUST NOT point to two products."

        final existingAlias =
            await (_db.select(_db.productAliases)
                  ..where((tbl) => tbl.normalizedAlias.equals(normalized))
                  ..limit(1))
                .getSingleOrNull();
        if (existingAlias != null) {
          return const Err(
            ValidationFailure(
              fields: {'canonicalName': 'Produto já existe com este nome.'},
            ),
          );
        }

        final now = _clock.nowUtc().toIso8601String();
        final productId = _idGen.newId();

        // 1. Inserir o produto
        await _db
            .into(_db.products)
            .insert(
              ProductsCompanion(
                id: Value(productId),
                canonicalName: Value(p.canonicalName),
                categoryId: Value(p.categoryId),
                defaultUnit: Value(p.defaultUnit.name),
                packageSizeMilli: Value(p.packageSizeMilli),
                isArchived: const Value(false),
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );

        // 2. Insert canonical name alias (RN-023)
        final aliasId = _idGen.newId();
        await _db
            .into(_db.productAliases)
            .insert(
              ProductAliasesCompanion(
                id: Value(aliasId),
                productId: Value(productId),
                alias: Value(p.canonicalName),
                normalizedAlias: Value(normalized),
                source: const Value('user'),
                createdAt: Value(now),
              ),
            );

        return Ok(
          Product(
            id: productId,
            canonicalName: p.canonicalName,
            categoryId: p.categoryId,
            defaultUnit: p.defaultUnit,
            packageSizeMilli: p.packageSizeMilli,
            createdAt: DateTime.parse(now),
            updatedAt: DateTime.parse(now),
          ),
        );
      });
    } catch (e) {
      return Err(StorageFailure(detail: 'Erro ao criar produto', cause: e));
    }
  }

  @override
  Future<Result<Product, Failure>> addAlias(
    ProductId id,
    String alias,
    AliasSource source,
  ) async {
    final normalized = normalizeProductName(alias);
    if (normalized.isEmpty) {
      return const Err(
        ValidationFailure(fields: {'alias': 'Apelido não pode ser vazio.'}),
      );
    }

    try {
      return await _db.transaction(() async {
        final conflictResult = await checkAliasConflict(alias);
        if (conflictResult.isErr) return Err(conflictResult.failureOrNull!);
        final conflict = conflictResult.valueOrNull;

        if (conflict != null) {
          if (conflict.existingProductId != id) {
            return const Err(
              ValidationFailure(
                fields: {'alias': 'Este apelido já pertence a outro produto.'},
              ),
            );
          } else {
            // Already has this alias on this product
            final p = await _getProduct(id);
            if (p == null) {
              return const Err(
                NotFoundFailure(what: 'Produto não encontrado.'),
              );
            }
            return Ok(p);
          }
        }

        final now = _clock.nowUtc().toIso8601String();
        final aliasId = _idGen.newId();

        await _db
            .into(_db.productAliases)
            .insert(
              ProductAliasesCompanion(
                id: Value(aliasId),
                productId: Value(id),
                alias: Value(alias),
                normalizedAlias: Value(normalized),
                source: Value(source.name),
                createdAt: Value(now),
              ),
            );

        await (_db.update(_db.products)..where((tbl) => tbl.id.equals(id)))
            .write(ProductsCompanion(updatedAt: Value(now)));

        final p = await _getProduct(id);
        if (p == null) {
          return const Err(NotFoundFailure(what: 'Produto não encontrado.'));
        }
        return Ok(p);
      });
    } catch (e) {
      return Err(StorageFailure(detail: 'Erro ao adicionar apelido', cause: e));
    }
  }

  @override
  Future<Result<Product, Failure>> setCanonicalName(
    ProductId id,
    String canonicalName,
  ) async {
    final trimmed = canonicalName.trim();
    final normalized = normalizeProductName(trimmed);
    if (trimmed.isEmpty || normalized.isEmpty) {
      return const Err(
        ValidationFailure(
          fields: {'canonicalName': 'O nome padrão não pode ser vazio.'},
        ),
      );
    }

    try {
      return await _db.transaction(() async {
        final productRow = await (_db.select(
          _db.products,
        )..where((tbl) => tbl.id.equals(id))).getSingleOrNull();
        if (productRow == null) {
          return const Err(NotFoundFailure(what: 'Produto não encontrado.'));
        }

        final existingAlias =
            await (_db.select(_db.productAliases)
                  ..where((tbl) => tbl.normalizedAlias.equals(normalized))
                  ..limit(1))
                .getSingleOrNull();

        if (existingAlias != null && existingAlias.productId != id) {
          return const Err(
            ValidationFailure(
              fields: {'alias': 'Este apelido já pertence a outro produto.'},
            ),
          );
        }

        final now = _clock.nowUtc().toIso8601String();

        // Preserve previous canonical name as an alias (RN-023, RN-035)
        final prevNormalized = normalizeProductName(productRow.canonicalName);
        if (prevNormalized.isNotEmpty) {
          final prevAliasRow =
              await (_db.select(
                    _db.productAliases,
                  )..where((tbl) => tbl.normalizedAlias.equals(prevNormalized)))
                  .getSingleOrNull();
          if (prevAliasRow == null) {
            await _db
                .into(_db.productAliases)
                .insert(
                  ProductAliasesCompanion(
                    id: Value(_idGen.newId()),
                    productId: Value(id),
                    alias: Value(productRow.canonicalName),
                    normalizedAlias: Value(prevNormalized),
                    source: Value(AliasSource.user.name),
                    createdAt: Value(now),
                  ),
                );
          }
        }

        // Ensure new canonical name is also present in product_aliases (RN-023)
        if (existingAlias == null) {
          await _db
              .into(_db.productAliases)
              .insert(
                ProductAliasesCompanion(
                  id: Value(_idGen.newId()),
                  productId: Value(id),
                  alias: Value(trimmed),
                  normalizedAlias: Value(normalized),
                  source: Value(AliasSource.user.name),
                  createdAt: Value(now),
                ),
              );
        } else if (existingAlias.alias != trimmed) {
          await (_db.update(_db.productAliases)
                ..where((tbl) => tbl.id.equals(existingAlias.id)))
              .write(ProductAliasesCompanion(alias: Value(trimmed)));
        }

        await (_db.update(
          _db.products,
        )..where((tbl) => tbl.id.equals(id))).write(
          ProductsCompanion(
            canonicalName: Value(trimmed),
            updatedAt: Value(now),
          ),
        );

        final updated = await _getProduct(id);
        if (updated == null) {
          return const Err(NotFoundFailure(what: 'Produto não encontrado.'));
        }
        return Ok(updated);
      });
    } catch (e) {
      return Err(
        StorageFailure(detail: 'Erro ao definir nome padrão', cause: e),
      );
    }
  }

  @override
  @override
  Future<Result<Product, Failure>> separateAlias(String aliasId) =>
      separateProductAlias(_db, _idGen, _clock, _getProduct, aliasId);

  @override
  Future<Result<void, Failure>> removeAlias(String aliasId) =>
      removeProductAlias(_db, _clock, aliasId);

  @override
  Future<Result<AliasConflict?, Failure>> checkAliasConflict(
    String alias,
  ) async {
    final normalized = normalizeProductName(alias);
    if (normalized.isEmpty) return const Ok(null);

    try {
      final row =
          await (_db.select(_db.productAliases).join([
                  innerJoin(
                    _db.products,
                    _db.products.id.equalsExp(_db.productAliases.productId),
                  ),
                ])
                ..where(
                  _db.productAliases.normalizedAlias.equals(normalized) &
                      _db.products.isArchived.equals(false),
                )
                ..limit(1))
              .getSingleOrNull();
      if (row != null) {
        final existing = row.readTable(_db.productAliases);
        return Ok(
          AliasConflict(alias: alias, existingProductId: existing.productId),
        );
      }
      return const Ok(null);
    } catch (e) {
      return Err(
        StorageFailure(detail: 'Erro ao checar conflito de apelido', cause: e),
      );
    }
  }

  @override
  Future<Result<void, Failure>> registerDenial(
    ProductId id,
    String rawText,
  ) async {
    final normalized = normalizeProductName(rawText);
    if (normalized.isEmpty) {
      return const Err(
        ValidationFailure(fields: {'rawText': 'Texto não pode ser vazio.'}),
      );
    }

    try {
      return await _db.transaction(() async {
        final existing =
            await (_db.select(_db.productDenials)
                  ..where((tbl) => tbl.productId.equals(id))
                  ..where((tbl) => tbl.normalizedText.equals(normalized)))
                .getSingleOrNull();

        if (existing != null) {
          return const Ok(null);
        }

        final now = _clock.nowUtc().toIso8601String();
        final denialId = _idGen.newId();

        await _db
            .into(_db.productDenials)
            .insert(
              ProductDenialsCompanion(
                id: Value(denialId),
                productId: Value(id),
                rawText: Value(rawText),
                normalizedText: Value(normalized),
                createdAt: Value(now),
              ),
            );

        return const Ok(null);
      });
    } catch (e) {
      return Err(StorageFailure(detail: 'Erro ao registrar negação', cause: e));
    }
  }

  Future<Product?> _getProduct(String id) async {
    final row = await (_db.select(
      _db.products,
    )..where((tbl) => tbl.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    return Product(
      id: row.id,
      canonicalName: row.canonicalName,
      categoryId: row.categoryId ?? '',
      defaultUnit: Unit.values.firstWhere((u) => u.name == row.defaultUnit),
      packageSizeMilli: row.packageSizeMilli,
      isArchived: row.isArchived,
      createdAt: row.createdAt != null
          ? DateTime.parse(row.createdAt!)
          : _clock.nowUtc(),
      updatedAt: row.updatedAt != null
          ? DateTime.parse(row.updatedAt!)
          : _clock.nowUtc(),
    );
  }

  @override
  @override
  Future<Result<List<Product>, Failure>> search(
    String query, {
    int limit = 50,
  }) => searchProducts(_db, _clock, query, limit: limit);

  @override
  Future<Result<MergeReceipt, Failure>> merge({
    required ProductId from,
    required ProductId into,
  }) => mergeProducts(_db, _idGen, _clock, from: from, into: into);

  @override
  Future<Result<void, Failure>> undoMerge(MergeReceiptId id) =>
      undoProductMerge(_db, _clock, id);

  @override
  Future<Result<ProductIndex, Failure>> buildIndex() =>
      buildProductIndex(_db, _clock);

  @override
  Future<Result<bool, Failure>> hasHistory(ProductId id) =>
      productHasHistory(_db, id);

  Future<Result<void, Failure>> archive(ProductId id) async {
    try {
      final now = _clock.nowUtc().toIso8601String();
      await (_db.update(_db.products)..where((tbl) => tbl.id.equals(id))).write(
        ProductsCompanion(isArchived: const Value(true), updatedAt: Value(now)),
      );
      return const Ok(null);
    } catch (e) {
      return Err(StorageFailure(detail: 'Erro ao arquivar produto', cause: e));
    }
  }

  @override
  Future<Result<void, Failure>> delete(ProductId id) async {
    try {
      return await _db.transaction(() async {
        await (_db.delete(
          _db.productAliases,
        )..where((tbl) => tbl.productId.equals(id))).go();
        await (_db.delete(
          _db.productDenials,
        )..where((tbl) => tbl.productId.equals(id))).go();
        await (_db.delete(
          _db.products,
        )..where((tbl) => tbl.id.equals(id))).go();
        return const Ok(null);
      });
    } catch (e) {
      return Err(StorageFailure(detail: 'Erro ao excluir produto', cause: e));
    }
  }
}

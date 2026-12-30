import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/id/id_generator.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/features/products/data/product_dao.dart';
import 'package:my_sweet_home/features/products/domain/product.dart';
import 'package:my_sweet_home/features/products/domain/product_repository.dart';

void main() {
  late AppDatabase db;
  late ProductDao dao;

  setUp(() async {
    db = AppDatabase.memory();
    dao = ProductDao(db, const UuidV7Generator(), const SystemClock());
    await db
        .into(db.categories)
        .insert(
          CategoriesCompanion.insert(
            id: 'cat',
            name: 'General',
            kind: 'product',
            iconKey: 'tag',
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'merge rejects self-merge and migrates/restores stock and denials',
    () async {
      final a = (await dao.create(
        const NewProduct(
          canonicalName: 'Milk',
          categoryId: 'cat',
          defaultUnit: Unit.un,
        ),
      )).valueOrNull!;
      final b = (await dao.create(
        const NewProduct(
          canonicalName: 'Dairy',
          categoryId: 'cat',
          defaultUnit: Unit.un,
        ),
      )).valueOrNull!;

      expect((await dao.merge(from: a.id, into: a.id)).isErr, isTrue);

      await dao.registerDenial(a.id, 'soy milk');
      await dao.registerDenial(b.id, 'soy milk');
      await dao.registerDenial(a.id, 'oat milk');
      await db.customStatement(
        "INSERT INTO stock_items (id, product_id, quantity_milli, unit) VALUES ('st-1', ?, 1000, 'unit');",
        [a.id],
      );

      expect((await dao.hasHistory(a.id)).valueOrNull, isTrue);

      final receipt = (await dao.merge(from: a.id, into: b.id)).valueOrNull!;
      final stockAfterMerge = await (db.select(
        db.stockItems,
      )..where((t) => t.id.equals('st-1'))).getSingle();
      expect(stockAfterMerge.productId, b.id);

      final bDenials = await (db.select(
        db.productDenials,
      )..where((t) => t.productId.equals(b.id))).get();
      expect(bDenials.map((d) => d.normalizedText).toSet(), {
        'soy milk',
        'oat milk',
      });

      final undoRes = await dao.undoMerge(receipt.id);
      expect(undoRes.isOk, isTrue);

      final stockAfterUndo = await (db.select(
        db.stockItems,
      )..where((t) => t.id.equals('st-1'))).getSingle();
      expect(stockAfterUndo.productId, a.id);
    },
  );

  test('hasHistory ignores items from soft-deleted purchases', () async {
    final p = (await dao.create(
      const NewProduct(
        canonicalName: 'Sugar',
        categoryId: 'cat',
        defaultUnit: Unit.un,
      ),
    )).valueOrNull!;

    await db.customStatement(
      "INSERT INTO purchases (id, purchased_at, total_cents, source, deleted_at) "
      "VALUES ('pur-del', '2026-10-15T10:00:00.000Z', 500, 'manual', '2026-10-16T10:00:00.000Z');",
    );
    await db.customStatement(
      "INSERT INTO purchase_items (id, purchase_id, product_id, raw_description, quantity_milli, unit, unit_price_cents, total_price_cents, position) "
      "VALUES ('pi-del', 'pur-del', ?, 'Sugar', 1000, 'kg', 500, 500, 0);",
      [p.id],
    );

    expect((await dao.hasHistory(p.id)).valueOrNull, isFalse);
  });

  test('separateAlias uses exact normalized match', () async {
    final p = (await dao.create(
      const NewProduct(
        canonicalName: 'Milk',
        categoryId: 'cat',
        defaultUnit: Unit.un,
      ),
    )).valueOrNull!;
    await dao.addAlias(p.id, 'Skim Milk', AliasSource.user);

    final aliasRow = await (db.select(
      db.productAliases,
    )..where((t) => t.normalizedAlias.equals('skim milk'))).getSingle();

    await db.customStatement(
      "INSERT INTO purchases (id, purchased_at, total_cents, source) "
      "VALUES ('pur-1', '2026-10-15T10:00:00.000Z', 1000, 'manual');",
    );
    await db.customStatement(
      "INSERT INTO purchase_items (id, purchase_id, product_id, raw_description, quantity_milli, unit, unit_price_cents, total_price_cents, position) "
      "VALUES ('pi-exact', 'pur-1', ?, 'Skim Milk', 1000, 'unit', 500, 500, 0), "
      "('pi-super', 'pur-1', ?, 'Skim Milk Zero Lactose', 1000, 'unit', 500, 500, 1);",
      [p.id, p.id],
    );

    final sep = (await dao.separateAlias(aliasRow.id)).valueOrNull!;
    final exactItem = await (db.select(
      db.purchaseItems,
    )..where((t) => t.id.equals('pi-exact'))).getSingle();
    final superItem = await (db.select(
      db.purchaseItems,
    )..where((t) => t.id.equals('pi-super'))).getSingle();
    expect(exactItem.productId, sep.id);
    expect(superItem.productId, p.id);
  });

  test('buildIndex and checkAliasConflict ignore archived products', () async {
    final p = (await dao.create(
      const NewProduct(
        canonicalName: 'Old Rice',
        categoryId: 'cat',
        defaultUnit: Unit.un,
      ),
    )).valueOrNull!;
    await dao.registerDenial(p.id, 'brown rice');
    await (db.update(db.products)..where((t) => t.id.equals(p.id))).write(
      const ProductsCompanion(isArchived: Value(true)),
    );

    final conflict = (await dao.checkAliasConflict('Old Rice')).valueOrNull;
    expect(conflict, isNull);

    final idx = (await dao.buildIndex()).valueOrNull!;
    expect(idx.aliases.any((a) => a.productId == p.id), isFalse);
    expect(idx.denials.any((d) => d.productId == p.id), isFalse);
  });
}

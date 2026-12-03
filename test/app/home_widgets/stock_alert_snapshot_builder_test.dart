import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/builders/stock_alert_snapshot_builder.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/extras/domain/stock_item.dart';
import 'package:my_sweet_home/features/products/domain/matcher.dart';
import 'package:my_sweet_home/features/products/domain/product.dart';
import 'package:my_sweet_home/features/products/domain/product_repository.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_stock_repository.dart';

void main() {
  final now = DateTime.utc(2026, 12, 2, 10);
  late _FaultyStockRepo stockRepo;
  late _FakeProductRepo productRepo;
  late StockAlertSnapshotBuilder builder;

  Future<Map<String, Object?>?> run() =>
      builder.buildPayload(hideValues: false, nowUtc: now);

  setUp(() {
    stockRepo = _FaultyStockRepo(FakeClock(now));
    productRepo = _FakeProductRepo();
    builder = StockAlertSnapshotBuilder(
      stockRepository: stockRepo,
      productRepository: productRepo,
    );
  });

  group('StockAlertSnapshotBuilder', () {
    test('sorts critical/warning, normalizes units, caps at 20', () async {
      productRepo.seedPairs(
        'p1:Milk,p2:Butter,p3:Rice,p4:Sugar,p5:apple,p6:Banana,p7:Coffee,p8:Beans',
      );
      stockRepo.seed([
        _s('s-ok-dim', 'p4', 1500000, Unit.g, 1000, Unit.kg),
        _s('s-ok-cross', 'p8', 2000, Unit.un, 1500, Unit.g),
        _s('s-ok-none', 'p7', 1000, Unit.un),
        _s('s-warn-cross', 'p6', 1000, Unit.un, 1500, Unit.g),
        _s('s-warn-a', 'p5', 1000, Unit.un, 2000, Unit.un),
        _s('s-warn-dim', 'p3', 500000, Unit.g, 1000, Unit.kg),
        _s('s-warn-frac', 'p7', 250, Unit.l, 1000, Unit.l),
        _s('s-crit-0', 'p1', 0, Unit.un, 2000, Unit.un),
        _s('s-crit-neg', 'p2', -500, Unit.g, 500, Unit.g),
      ]);

      final payload = await run();
      expect(builder.kind, HomeWidgetKind.stockAlert);
      expect(payload!['totalAlerts'], 6);
      expect(payload['overflowCount'], 0);
      expect(_fmt(payload), [
        's-crit-neg|critical|-0.5 g|Butter',
        's-crit-0|critical|0 un|Milk',
        's-warn-a|warning|1 un|apple',
        's-warn-cross|warning|1 un|Banana',
        's-warn-frac|warning|0.25 l|Coffee',
        's-warn-dim|warning|500 g|Rice',
      ]);

      stockRepo.seed([
        for (var i = 0; i < 22; i++)
          _s('s-$i', 'p1', 0, Unit.un, 1000, Unit.un),
      ]);
      final capped = (await run())!;
      expect((capped['items'] as List).length, 20);
      expect(capped['overflowCount'], 2);
    });

    test('tie-breaks equal normalized qty and name by id', () async {
      productRepo.seedPairs('p1:Flour');
      stockRepo.seed([
        _s('s-2', 'p1', 500, Unit.g, 1000, Unit.g),
        _s('s-1', 'p1', 500, Unit.g, 1000, Unit.g),
        _s('s-3', 'p1', 1500, Unit.kg, 2000, Unit.kg),
      ]);
      expect(_fmt((await run())!), [
        's-1|warning|0.5 g|Flour',
        's-2|warning|0.5 g|Flour',
        's-3|warning|1.5 kg|Flour',
      ]);
    });

    test('returns empty items when stock is empty or healthy', () async {
      expect(await run(), {
        'totalAlerts': 0,
        'overflowCount': 0,
        'items': <Object>[],
      });
      stockRepo.seed([
        _s('s-ok', 'p1', 3000, Unit.un, 1000, Unit.un),
        _s('s-no-th', 'p2', 1000, Unit.un),
      ]);
      expect(await run(), {
        'totalAlerts': 0,
        'overflowCount': 0,
        'items': <Object>[],
      });
    });

    test('falls back to productId on missing, blank, Err, or throw', () async {
      productRepo.seedPairs('p-blank:   ');
      stockRepo.seed([
        _s('s-1', 'p-missing', 0, Unit.un),
        _s('s-2', 'p-blank', 0, Unit.un),
      ]);
      for (final mode in ['ok', 'err', 'throw']) {
        productRepo.failIndex = mode == 'err';
        productRepo.throwIndex = mode == 'throw';
        expect(_fmt((await run())!), [
          's-2|critical|0 un|p-blank',
          's-1|critical|0 un|p-missing',
        ]);
      }
    });

    test('returns null when stockRepository fails or throws', () async {
      stockRepo.failGet = true;
      expect(await run(), isNull);
      stockRepo.failGet = false;
      stockRepo.throwGet = true;
      expect(await run(), isNull);
    });
  });
}

List<String> _fmt(Map<String, Object?> payload) => (payload['items']! as List)
    .cast<Map<String, Object?>>()
    .map((e) => '${e['id']}|${e['severity']}|${e['quantityText']}|${e['name']}')
    .toList();

StockItem _s(String id, String pid, int qm, Unit qu, [int? tm, Unit? tu]) =>
    StockItem(
      id: id,
      productId: pid,
      quantity: Quantity(qm, qu),
      lowStockThreshold: tm == null ? null : Quantity(tm, tu!),
    );

class _FaultyStockRepo extends FakeStockRepository {
  _FaultyStockRepo(super.clock);
  final List<StockItem> _seeded = [];
  bool failGet = false;
  bool throwGet = false;

  void seed(List<StockItem> items) => _seeded
    ..clear()
    ..addAll(items);

  @override
  Future<Result<List<StockItem>, Failure>> getStockItems() async {
    if (throwGet) throw StateError('db crashed');
    if (failGet) return const Err(StorageFailure(detail: 'err'));
    return Ok(List<StockItem>.unmodifiable(_seeded));
  }
}

class _FakeProductRepo implements ProductRepository {
  final List<Product> products = [];
  bool failIndex = false;
  bool throwIndex = false;

  void seedPairs(String pairs) {
    final t = DateTime.utc(2026, 12, 1);
    for (final entry in pairs.split(',')) {
      final parts = entry.split(':');
      products.add(
        Product(
          id: parts[0],
          canonicalName: parts[1],
          categoryId: 'c1',
          defaultUnit: Unit.un,
          createdAt: t,
          updatedAt: t,
        ),
      );
    }
  }

  @override
  Future<Result<ProductIndex, Failure>> buildIndex() async {
    if (throwIndex) throw StateError('index crashed');
    if (failIndex) return const Err(StorageFailure(detail: 'err'));
    return Ok(
      ProductIndex(products: products, aliases: const [], denials: const []),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/extras/domain/stock_consumption_estimate.dart';
import 'package:my_sweet_home/features/extras/domain/stock_item.dart';
import 'package:my_sweet_home/features/extras/domain/stock_repository.dart';
import 'package:my_sweet_home/features/prices/domain/usecases/sync_purchase_to_stock_usecase.dart';

class _FakeStockRepo implements StockRepository {
  final Map<String, StockItem> byProduct = {};
  final Set<String> failUpsertIds = {};

  @override
  Future<Result<StockItem?, Failure>> getStockItemByProductId(
    String productId,
  ) async => Ok(byProduct[productId]);

  @override
  Future<Result<StockItem, Failure>> upsertStockItem({
    String? id,
    required String productId,
    required Quantity quantity,
    Quantity? lowStockThreshold,
    DateTime? lastRestockedAt,
  }) async {
    if (failUpsertIds.contains(productId)) {
      return const Err(StorageFailure(detail: 'write failed'));
    }
    final item = StockItem(
      id: id ?? 's-$productId',
      productId: productId,
      quantity: quantity,
      lowStockThreshold: lowStockThreshold,
      lastRestockedAt: lastRestockedAt,
    );
    byProduct[productId] = item;
    return Ok(item);
  }

  @override
  Future<Result<List<StockItem>, Failure>> getStockItems() async =>
      Ok(byProduct.values.toList());

  @override
  Future<Result<void, Failure>> deleteStockItem(String id) async =>
      const Ok(null);

  @override
  Future<Result<StockConsumptionEstimate, Failure>> getConsumptionEstimate(
    String productId,
  ) => throw UnimplementedError();
}

void main() {
  final now = DateTime.utc(2026, 12, 28, 12);

  test(
    'increments existing stock, creates missing, aggregates duplicates',
    () async {
      final repo = _FakeStockRepo();
      repo.byProduct['p1'] = const StockItem(
        id: 's-p1',
        productId: 'p1',
        quantity: Quantity(2000, Unit.un),
      );
      final useCase = SyncPurchaseToStockUseCase(repo);

      final report = await useCase([
        const PurchasedStockDelta(
          productId: 'p1',
          quantity: Quantity(1000, Unit.un),
        ),
        const PurchasedStockDelta(
          productId: 'p1',
          quantity: Quantity(2000, Unit.un),
        ),
        const PurchasedStockDelta(
          productId: 'p2',
          quantity: Quantity(500, Unit.g),
        ),
      ], restockedAtUtc: now);

      expect(report.updatedCount, 2);
      expect(report.hasWarnings, isFalse);
      expect(repo.byProduct['p1']!.quantity, const Quantity(5000, Unit.un));
      expect(repo.byProduct['p2']!.quantity, const Quantity(500, Unit.g));
    },
  );

  test('skips unit mismatches and isolates per-item failures', () async {
    final repo = _FakeStockRepo();
    repo.byProduct['p1'] = const StockItem(
      id: 's-p1',
      productId: 'p1',
      quantity: Quantity(1000, Unit.kg),
    );
    repo.failUpsertIds.add('p2');
    final useCase = SyncPurchaseToStockUseCase(repo);

    final report = await useCase([
      const PurchasedStockDelta(
        productId: 'p1',
        quantity: Quantity(2000, Unit.un),
      ),
      const PurchasedStockDelta(
        productId: 'p2',
        quantity: Quantity(1000, Unit.un),
      ),
    ], restockedAtUtc: now);

    expect(report.updatedCount, 0);
    expect(report.skippedMismatches, 1);
    expect(report.failures, hasLength(1));
    expect(report.hasWarnings, isTrue);
  });
}

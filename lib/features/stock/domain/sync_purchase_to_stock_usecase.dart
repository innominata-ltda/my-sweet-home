import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/stock/domain/stock_repository.dart';

/// A purchased product quantity eligible for syncing into pantry stock.
final class PurchasedStockDelta {
  const PurchasedStockDelta({required this.productId, required this.quantity});

  final String productId;
  final Quantity quantity;
}

/// Outcome of syncing a saved purchase into pantry stock.
final class PurchaseStockSyncReport {
  const PurchaseStockSyncReport({
    required this.updatedCount,
    required this.skippedMismatches,
    required this.failures,
  });

  final int updatedCount;
  final int skippedMismatches;
  final List<Failure> failures;

  bool get hasWarnings => skippedMismatches > 0 || failures.isNotEmpty;
}

/// Best-effort use case that increments (or creates) pantry stock items
/// from purchased line items without risking purchase persistence.
class SyncPurchaseToStockUseCase {
  const SyncPurchaseToStockUseCase(this._stockRepository);

  final StockRepository _stockRepository;

  Future<PurchaseStockSyncReport> call(
    List<PurchasedStockDelta> deltas, {
    required DateTime restockedAtUtc,
  }) async {
    final aggregated = <String, Quantity>{};
    var skippedMismatches = 0;

    for (final delta in deltas) {
      if (delta.quantity.valueMilli <= 0) continue;
      final existing = aggregated[delta.productId];
      if (existing == null) {
        aggregated[delta.productId] = delta.quantity;
      } else if (existing.unit.dimension == delta.quantity.unit.dimension) {
        final converted = existing.unit == delta.quantity.unit
            ? delta.quantity
            : delta.quantity.convertTo(existing.unit);
        aggregated[delta.productId] = Quantity(
          existing.valueMilli + converted.valueMilli,
          existing.unit,
        );
      } else {
        skippedMismatches++;
      }
    }

    var updatedCount = 0;
    final failures = <Failure>[];

    for (final entry in aggregated.entries) {
      final productId = entry.key;
      final added = entry.value;

      final currentRes = await _stockRepository.getStockItemByProductId(
        productId,
      );
      if (currentRes.isErr) {
        failures.add(currentRes.failureOrNull!);
        continue;
      }

      final current = currentRes.valueOrNull;
      final Quantity nextQty;
      if (current == null) {
        nextQty = added;
      } else if (current.quantity.unit.dimension == added.unit.dimension) {
        final converted = current.quantity.unit == added.unit
            ? added
            : added.convertTo(current.quantity.unit);
        nextQty = Quantity(
          current.quantity.valueMilli + converted.valueMilli,
          current.quantity.unit,
        );
      } else {
        skippedMismatches++;
        continue;
      }

      final upsertRes = await _stockRepository.upsertStockItem(
        id: current?.id,
        productId: productId,
        quantity: nextQty,
        lowStockThreshold: current?.lowStockThreshold,
        lastRestockedAt: restockedAtUtc,
      );
      if (upsertRes.isErr) {
        failures.add(upsertRes.failureOrNull!);
      } else {
        updatedCount++;
      }
    }

    return PurchaseStockSyncReport(
      updatedCount: updatedCount,
      skippedMismatches: skippedMismatches,
      failures: failures,
    );
  }
}

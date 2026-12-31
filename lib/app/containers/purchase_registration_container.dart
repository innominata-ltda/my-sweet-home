import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/features/prices/presentation/providers/purchase_registration_state.dart';
import 'package:my_sweet_home/features/prices/presentation/purchase_registration_page.dart';
import 'package:my_sweet_home/features/stock/data/stock_repository_provider.dart';
import 'package:my_sweet_home/features/stock/domain/sync_purchase_to_stock_usecase.dart';
import 'package:my_sweet_home/features/stock/presentation/stock_providers.dart';

/// Composition-root container wiring [PurchaseRegistrationPage] with stock
/// synchronization on purchase completion.
class PurchaseRegistrationContainer extends ConsumerWidget {
  const PurchaseRegistrationContainer({super.key, this.initialItems});

  final List<InitialPurchaseItemDraft>? initialItems;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PurchaseRegistrationPage(
      initialItems: initialItems,
      onSyncPurchaseToStock: (items) async {
        final deltas = items
            .where((i) => i.product != null && i.quantity != null)
            .map(
              (i) => PurchasedStockDelta(
                productId: i.product!.id,
                quantity: i.quantity!,
              ),
            )
            .toList(growable: false);
        if (deltas.isEmpty) return false;
        final useCase = SyncPurchaseToStockUseCase(
          ref.read(stockRepositoryProvider),
        );
        final report = await useCase(
          deltas,
          restockedAtUtc: ref.read(clockProvider).nowUtc(),
        );
        ref.invalidate(stockControllerProvider);
        return report.hasWarnings;
      },
    );
  }
}

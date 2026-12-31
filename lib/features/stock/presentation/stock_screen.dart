import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/design_system/components/app_button.dart';
import 'package:my_sweet_home/design_system/components/app_card.dart';
import 'package:my_sweet_home/design_system/components/app_confirm_sheet.dart';
import 'package:my_sweet_home/design_system/components/app_empty_state.dart';
import 'package:my_sweet_home/design_system/components/app_loading.dart';
import 'package:my_sweet_home/design_system/components/app_scaffold.dart';
import 'package:my_sweet_home/design_system/components/app_text_field.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';
import 'package:my_sweet_home/design_system/theme/spacing.dart';
import 'package:my_sweet_home/features/stock/domain/stock_item.dart';
import 'package:my_sweet_home/features/products/presentation/providers/product_detail_provider.dart';

import 'package:my_sweet_home/features/stock/presentation/stock_providers.dart';

/// Resolves or creates a product ID for a newly entered stock item name.
typedef ResolveStockProductId = Future<String> Function({
  required String name,
  required Unit unit,
});

/// Adds a stock item to the default shopping list and returns the list name.
typedef AddStockItemToListCallback = Future<Result<String, Failure>> Function({
  required String productId,
  required String displayName,
  required Unit unit,
  required String defaultListName,
});

String _unitLabel(AppLocalizations l10n, Unit unit) => switch (unit) {
  Unit.un => l10n.stockUnitUn,
  Unit.pack => l10n.stockUnitPack,
  Unit.kg => 'kg',
  Unit.g => 'g',
  Unit.l => 'L',
  Unit.ml => 'ml',
};

class StockScreen extends ConsumerStatefulWidget {
  const StockScreen({
    super.key,
    this.onResolveOrCreateProductId,
    this.onAddToShoppingList,
  });

  final ResolveStockProductId? onResolveOrCreateProductId;
  final AddStockItemToListCallback? onAddToShoppingList;

  @override
  ConsumerState<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends ConsumerState<StockScreen> {
  final _productNameController = TextEditingController();
  final _quantityController = TextEditingController();
  Unit _selectedUnit = Unit.un;

  @override
  void dispose() {
    _productNameController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  void _showAddStockDialog() {
    final l10n = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(l10n.stockRegisterTitle),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppTextField(
                    label: l10n.stockProductNameLabel,
                    hint: l10n.stockProductNameHint,
                    textInputAction: TextInputAction.next,
                    controller: _productNameController,
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    label: l10n.stockApproxQuantityLabel,
                    hint: l10n.stockApproxQuantityHint,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.done,
                    controller: _quantityController,
                  ),
                  const SizedBox(height: 12),
                  DropdownButton<Unit>(
                    value: _selectedUnit,
                    isExpanded: true,
                    items: Unit.values.map((u) {
                      return DropdownMenuItem(
                        value: u,
                        child: Text(_unitLabel(l10n, u)),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => _selectedUnit = val);
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: Text(l10n.commonCancel),
                ),
                AppButton(
                  label: l10n.commonSave,
                  onPressed: () async {
                    final name = _productNameController.text.trim();
                    final qtyVal = int.tryParse(_quantityController.text) ?? 1;
                    if (name.isNotEmpty) {
                      final resolveProductId =
                          widget.onResolveOrCreateProductId;
                      final String productId = resolveProductId != null
                          ? await resolveProductId(
                              name: name,
                              unit: _selectedUnit,
                            )
                          : name;

                      final quantity = Quantity(qtyVal * 1000, _selectedUnit);
                      await ref
                          .read(stockControllerProvider)
                          .updateQuantity(
                            productId: productId,
                            quantity: quantity,
                          );
                      ref.invalidate(productDetailProvider(productId));
                      _productNameController.clear();
                      _quantityController.clear();
                      if (dialogCtx.mounted) {
                        Navigator.pop(dialogCtx);
                      }
                    }
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _adjustQuantity(
    BuildContext context,
    AppLocalizations l10n,
    StockItem item,
    int deltaMilli,
  ) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final nextMilli = (item.quantity.valueMilli + deltaMilli).clamp(0, 1 << 30);
    try {
      await ref
          .read(stockControllerProvider)
          .updateQuantity(
            productId: item.productId,
            quantity: Quantity(nextMilli, item.quantity.unit),
            lowStockThreshold: item.lowStockThreshold,
          );
    } catch (_) {
      messenger?.showSnackBar(SnackBar(content: Text(l10n.stockSaveError)));
    }
  }

  Future<void> _addToShoppingList(
    BuildContext context,
    AppLocalizations l10n,
    String productId,
    String displayName,
    Unit unit,
  ) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final addToList = widget.onAddToShoppingList;
    if (addToList == null) {
      messenger?.showSnackBar(
        SnackBar(content: Text(l10n.stockAddToListError)),
      );
      return;
    }
    try {
      final saveRes = await addToList(
        productId: productId,
        displayName: displayName,
        unit: unit,
        defaultListName: l10n.stockDefaultShoppingList,
      );
      if (!context.mounted) return;
      if (saveRes.isErr) {
        messenger?.showSnackBar(
          SnackBar(content: Text(l10n.stockAddToListError)),
        );
        return;
      }
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            l10n.stockAddedToList(displayName, saveRes.valueOrNull!),
          ),
        ),
      );
    } catch (_) {
      messenger?.showSnackBar(
        SnackBar(content: Text(l10n.stockAddToListError)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = ref.watch(stockControllerProvider);

    return AppScaffold(
      title: l10n.stockTitle,
      actions: [
        IconButton(
          key: const Key('add_stock_button'),
          icon: const Icon(AppIcons.add),
          tooltip: l10n.stockAddProductButton,
          onPressed: _showAddStockDialog,
        ),
      ],
      body: ValueListenableBuilder<StockState>(
        valueListenable: controller,
        builder: (context, stockState, child) {
          if (stockState.isLoading && stockState.items.isEmpty) {
            return const AppLoading();
          }

          if (stockState.failure != null && stockState.items.isEmpty) {
            return Center(
              child: Text(l10n.stockLoadError('${stockState.failure}')),
            );
          }

          if (stockState.items.isEmpty) {
            return AppEmptyState.mascot(
              mascotExpression: MascotExpression.shopping,
              title: l10n.stockEmptyTitle,
              description: l10n.stockEmptyDescription,
              actionLabel: l10n.stockAddProductButton,
              onAction: _showAddStockDialog,
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: stockState.items.length,
            itemBuilder: (context, index) {
              final item = stockState.items[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: Spacing.sm),
                child: AppCard(
                  padding: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(Spacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Consumer(
                                builder: (context, ref, _) {
                                  final productAsync = ref.watch(
                                    productDetailProvider(item.productId),
                                  );
                                  final displayName =
                                      productAsync.value?.canonicalName ??
                                      l10n.stockProductFallback(item.productId);
                                  return Text(
                                    displayName,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                    overflow: TextOverflow.ellipsis,
                                  );
                                },
                              ),
                            ),
                            IconButton(
                              icon: const Icon(AppIcons.delete, size: 20),
                              tooltip: l10n.commonDelete,
                              onPressed: () async {
                                final confirmed = await AppConfirmSheet.show(
                                  context,
                                  title: l10n.commonDelete,
                                  message:
                                      ref
                                          .read(
                                            productDetailProvider(
                                              item.productId,
                                            ),
                                          )
                                          .value
                                          ?.canonicalName ??
                                      l10n.stockProductFallback(item.productId),
                                  confirmLabel: l10n.commonDelete,
                                  cancelLabel: l10n.commonCancel,
                                  isDanger: true,
                                  icon: AppIcons.delete,
                                );
                                if (confirmed == true && context.mounted) {
                                  ref
                                      .read(stockControllerProvider)
                                      .deleteItem(item.id);
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.stockReportedQuantity(
                                  item.quantity.displayValue.toStringAsFixed(1),
                                  _unitLabel(l10n, item.quantity.unit),
                                ),
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                            IconButton(
                              key: Key('stock_dec_${item.productId}'),
                              tooltip: l10n.stockDecreaseTooltip,
                              icon: const Icon(AppIcons.removeCircle),
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 44,
                              ),
                              onPressed: item.quantity.valueMilli > 0
                                  ? () => _adjustQuantity(
                                      context,
                                      l10n,
                                      item,
                                      -1000,
                                    )
                                  : null,
                            ),
                            IconButton(
                              key: Key('stock_inc_${item.productId}'),
                              tooltip: l10n.stockIncreaseTooltip,
                              icon: const Icon(AppIcons.addCircle),
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 44,
                              ),
                              onPressed: () =>
                                  _adjustQuantity(context, l10n, item, 1000),
                            ),
                            Consumer(
                              builder: (context, ref, _) {
                                final productAsync = ref.watch(
                                  productDetailProvider(item.productId),
                                );
                                final displayName =
                                    productAsync.value?.canonicalName ??
                                    item.productId;
                                return IconButton(
                                  key: Key('stock_to_list_${item.productId}'),
                                  tooltip: l10n.stockAddToListTooltip,
                                  icon: const Icon(AppIcons.sendToList),
                                  constraints: const BoxConstraints(
                                    minWidth: 44,
                                    minHeight: 44,
                                  ),
                                  onPressed: () => _addToShoppingList(
                                    context,
                                    l10n,
                                    item.productId,
                                    displayName,
                                    item.quantity.unit,
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Consumer(
                          builder: (context, ref, child) {
                            final estimateAsync = ref.watch(
                              stockEstimateProvider(item.productId),
                            );
                            return estimateAsync.when(
                              loading: () => const SizedBox.shrink(),
                              error: (_, _) => const SizedBox.shrink(),
                              data: (estimate) {
                                // RN-251 / CA-2.2: If fewer than 3 purchases, do not display estimate!
                                if (!estimate.hasEnoughHistory) {
                                  return Text(
                                    l10n.stockNoEstimate(
                                      estimate.purchaseCount,
                                    ),
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                  );
                                }

                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.stockAvgInterval(
                                        estimate.averageIntervalDays
                                                ?.toStringAsFixed(1) ??
                                            '0',
                                      ),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                    if (estimate.estimatedDaysRemaining != null)
                                      Text(
                                        l10n.stockEstimatedRemaining(
                                          estimate.estimatedDaysRemaining!,
                                        ),
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.bold,
                                            ),
                                      ),
                                    if (estimate.isLowStock) ...[
                                      const SizedBox(height: 4),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .errorContainer,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: Text(
                                          l10n.stockLowAlert,
                                          style: TextStyle(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onErrorContainer,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                );
                              },
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

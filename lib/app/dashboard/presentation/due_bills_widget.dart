import 'package:flutter/material.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/errors/user_message.dart';
import 'package:my_sweet_home/design_system/components/app_card.dart';
import 'package:my_sweet_home/design_system/components/app_empty_state.dart';
import 'package:my_sweet_home/design_system/components/app_loading.dart';
import 'package:my_sweet_home/design_system/components/app_undo_snack_bar.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';
import 'package:my_sweet_home/features/bills/domain/bill.dart';
import 'package:my_sweet_home/features/bills/domain/status_policy.dart';
import 'package:my_sweet_home/app/dashboard/presentation/due_bills_widget_controller.dart';

/// Widget de contas a vencer para a tela inicial / dashboard (RF-102, RN-253, CA-3.1, CA-3.2, CA-110.6, RN-284).
class DueBillsWidget extends StatelessWidget {
  const DueBillsWidget({
    super.key,
    required this.controller,
    this.title,
    this.onTapBill,
    this.onTapViewAll,
    this.onBillPaidChanged,
  });

  final DueBillsWidgetController controller;
  final String? title;
  final void Function(Bill bill)? onTapBill;
  final VoidCallback? onTapViewAll;
  final VoidCallback? onBillPaidChanged;

  Future<void> _handleMarkPaid(
    BuildContext context,
    AppLocalizations l10n,
    DueBillItem item,
  ) async {
    if (item.bill.amount == null && item.payment.paidAmount == null) {
      onTapBill?.call(item.bill);
      return;
    }
    final messenger = ScaffoldMessenger.maybeOf(context);
    final result = await controller.markPaid(item);
    if (!context.mounted) return;
    if (result.isErr) {
      messenger?.showSnackBar(SnackBar(content: Text(l10n.dueBillsPayError)));
      return;
    }
    onBillPaidChanged?.call();
    if (messenger == null) return;
    messenger.clearSnackBars();
    AppUndoSnackBar.show(
      context,
      message: l10n.dueBillsPaidMessage(item.bill.title),
      undoLabel: l10n.shoppingListUndo,
      onUndo: () async {
        final undoResult = await controller.undoPaid(item);
        if (!context.mounted) return;
        if (undoResult.isErr) {
          ScaffoldMessenger.maybeOf(context)
              ?.showSnackBar(SnackBar(content: Text(l10n.dueBillsUndoError)));
          return;
        }
        onBillPaidChanged?.call();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<DueBillsWidgetState>(
      valueListenable: controller,
      builder: (context, state, child) {
        if (state is DueBillsWidgetLoading) {
          return const AppCard(
            child: SizedBox(height: 100, child: Center(child: AppLoading())),
          );
        }

        if (state is DueBillsWidgetError) {
          final l10n =
              Localizations.of<AppLocalizations>(context, AppLocalizations) ??
              lookupAppLocalizations(const Locale('pt'));
          return AppCard(
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Text(
                l10n.dueBillsWidgetLoadError(userMessageFor(state.failure)),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          );
        }

        final l10n =
            Localizations.of<AppLocalizations>(context, AppLocalizations) ??
            lookupAppLocalizations(const Locale('pt'));
        final successState = state as DueBillsWidgetSuccess;
        final theme = Theme.of(context);

        return Semantics(
          container: true,
          label: l10n.dueBillsWidgetSemantics,
          child: AppCard(
            key: const Key('due_bills_widget_card'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Icon(
                            AppIcons.bill,
                            color: theme.colorScheme.primary,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              title ?? l10n.dueBillsDefaultTitle,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (successState.items.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${successState.items.length}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onPrimaryContainer,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (successState.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: AppEmptyState.mascot(
                      title: l10n.dueBillsEmptyTitle,
                      description: l10n.dueBillsEmptyDescription,
                      mascotExpression: MascotExpression.relaxed,
                      mascotSemanticLabel: l10n.mascotSemanticsRelaxed,
                    ),
                  )
                else
                  Column(
                    children: successState.items.map((item) {
                      final isLate = item.status == BillStatus.late;
                      final isDueToday = item.dueLabel == 'Vence hoje';

                      Color statusColor;
                      if (isLate) {
                        statusColor = theme.colorScheme.error;
                      } else if (isDueToday) {
                        statusColor = theme.colorScheme.tertiary;
                      } else {
                        statusColor = theme.colorScheme.secondary;
                      }

                      final String amountText;
                      if (successState.hideValues) {
                        amountText = 'R\$ ***';
                      } else if (item.amount != null) {
                        amountText = item.amount!.formatPtBr();
                      } else {
                        amountText = l10n.dueBillsVariableAmount;
                      }

                      return Semantics(
                        container: true,
                        label: successState.hideValues
                            ? l10n.dueBillsItemSemanticsHidden(
                                item.bill.title,
                                item.dueLabel,
                              )
                            : l10n.dueBillsItemSemanticsVisible(
                                item.bill.title,
                                item.dueLabel,
                                amountText,
                              ),
                        button: onTapBill != null,
                        child: Container(
                          key: Key('due_bill_item_${item.payment.id}'),
                          margin: const EdgeInsets.only(bottom: 8.0),
                          padding: const EdgeInsets.all(10.0),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isLate
                                  ? theme.colorScheme.error.withValues(
                                      alpha: 0.5,
                                    )
                                  : theme.colorScheme.outlineVariant.withValues(
                                      alpha: 0.3,
                                    ),
                            ),
                          ),
                          child: InkWell(
                            onTap: onTapBill != null
                                ? () => onTapBill!(item.bill)
                                : null,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.bill.title,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.dueLabel,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: statusColor,
                                              fontWeight: isLate || isDueToday
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  amountText,
                                  key: Key(
                                    'due_bill_amount_${item.payment.id}',
                                  ),
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                IconButton(
                                  key: Key('due_bill_pay_${item.payment.id}'),
                                  tooltip: l10n.dueBillsPayAction,
                                  icon: Icon(
                                    AppIcons.check,
                                    color: theme.colorScheme.primary,
                                  ),
                                  constraints: const BoxConstraints(
                                    minWidth: 44,
                                    minHeight: 44,
                                  ),
                                  onPressed: () =>
                                      _handleMarkPaid(context, l10n, item),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                if (onTapViewAll != null) ...[
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: onTapViewAll,
                      child: Text(l10n.dueBillsViewAll),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

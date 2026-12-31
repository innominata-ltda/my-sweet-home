import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:my_sweet_home/core/errors/user_message.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';
import 'package:my_sweet_home/design_system/components/app_empty_state.dart';
import 'package:my_sweet_home/design_system/components/app_error_state.dart';
import 'package:my_sweet_home/design_system/components/app_loading.dart';
import 'package:my_sweet_home/design_system/components/app_undo_snack_bar.dart';
import 'package:my_sweet_home/features/expenses/data/expense_providers.dart';
import 'package:my_sweet_home/features/expenses/domain/services/expense_exporter.dart';
import 'package:my_sweet_home/features/expenses/presentation/providers/current_month_provider.dart';
import 'package:my_sweet_home/features/expenses/presentation/providers/dashboard_provider.dart';
import 'package:my_sweet_home/features/expenses/presentation/providers/expense_list_provider.dart';
import 'package:my_sweet_home/core/trash/trash_policy.dart';
import 'package:my_sweet_home/core/time/year_month.dart';
import 'package:my_sweet_home/features/expenses/presentation/widgets/expenses_dashboard.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

typedef ShareExportedFileCallback = Future<void> Function(ExportedFile file);

enum _ExpensesMenuAction { economy, purchases, csv, pdf }

class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key, this.shareExportedFile});

  final ShareExportedFileCallback? shareExportedFile;

  Future<void> _defaultShareExportedFile(ExportedFile exported) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/${exported.name}');
    await file.writeAsBytes(exported.bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: exported.mimeType)],
        text: exported.name,
      ),
    );
  }

  Future<void> _exportMonth(
    BuildContext context,
    WidgetRef ref,
    YearMonth currentMonth,
    String format,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final exporter = ref.read(expenseExporterProvider);
    final range = currentMonth.bounds;

    final result = format == 'pdf'
        ? await exporter.toPdf(range)
        : await exporter.toCsv(range);

    switch (result) {
      case Err(:final failure):
        if (context.mounted) {
          final loc = AppLocalizations.of(context);
          messenger.showSnackBar(
            SnackBar(
              content: Text(loc.expensesExportError(userMessageFor(failure))),
            ),
          );
        }
      case Ok(:final value):
        final share = shareExportedFile ?? _defaultShareExportedFile;
        await share(value);
    }
  }

  String _formatMonthYear(AppLocalizations loc, YearMonth ym) {
    final parts = ym.iso.split('-');
    if (parts.length != 2) return ym.iso;
    final year = parts[0];
    final monthNames = [
      loc.monthJanuary,
      loc.monthFebruary,
      loc.monthMarch,
      loc.monthApril,
      loc.monthMay,
      loc.monthJune,
      loc.monthJuly,
      loc.monthAugust,
      loc.monthSeptember,
      loc.monthOctober,
      loc.monthNovember,
      loc.monthDecember,
    ];
    final mIndex = int.tryParse(parts[1]) ?? 1;
    final name = (mIndex >= 1 && mIndex <= 12)
        ? monthNames[mIndex - 1]
        : parts[1];
    return loc.monthYearFormat(name, year);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = AppLocalizations.of(context);
    final selectedMonth = ref.watch(selectedYearMonthProvider);
    final YearMonth currentMonth =
        selectedMonth ?? ref.watch(currentMonthProvider);
    final expenseListAsync = ref.watch(expenseListProvider(currentMonth));

    final categories =
        ref.watch(expenseCategoriesProvider).asData?.value ?? const [];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(AppIcons.chevronLeft, size: 20),
              tooltip: loc.commonPreviousMonth,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 44),
              onPressed: () {
                ref
                    .read(selectedYearMonthProvider.notifier)
                    .setMonth(currentMonth.previous);
              },
            ),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _formatMonthYear(loc, currentMonth),
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(AppIcons.chevronRight, size: 20),
              tooltip: loc.commonNextMonth,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 44),
              onPressed: () {
                ref
                    .read(selectedYearMonthProvider.notifier)
                    .setMonth(currentMonth.next);
              },
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('expenses_budget_button'),
            icon: const Icon(AppIcons.budget),
            tooltip: loc.expensesMonthBudgetTooltip,
            onPressed: () async {
              await context.push('/orcamento');
              ref.invalidate(dashboardSummaryProvider(currentMonth));
              ref.invalidate(currentMonthProvider);
            },
          ),
          PopupMenuButton<_ExpensesMenuAction>(
            key: const Key('expenses_more_menu_button'),
            icon: const Icon(AppIcons.more),
            tooltip: loc.expensesMoreOptionsTooltip,
            onSelected: (value) async {
              switch (value) {
                case _ExpensesMenuAction.economy:
                  await context.push('/economia');
                  break;
                case _ExpensesMenuAction.purchases:
                  await context.push('/compras');
                  break;
                case _ExpensesMenuAction.csv:
                  await _exportMonth(context, ref, currentMonth, 'csv');
                  break;
                case _ExpensesMenuAction.pdf:
                  await _exportMonth(context, ref, currentMonth, 'pdf');
                  break;
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                key: const Key('expenses_economy_button'),
                value: _ExpensesMenuAction.economy,
                child: Row(
                  children: [
                    const Icon(AppIcons.economy, size: 20),
                    const SizedBox(width: 12),
                    Flexible(child: Text(loc.economyTitle)),
                  ],
                ),
              ),
              PopupMenuItem(
                key: const Key('expenses_purchases_button'),
                value: _ExpensesMenuAction.purchases,
                child: Row(
                  children: [
                    const Icon(AppIcons.bill, size: 20),
                    const SizedBox(width: 12),
                    Flexible(child: Text(loc.expensesPurchasesReceiptsTooltip)),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                key: const Key('expenses_export_csv'),
                value: _ExpensesMenuAction.csv,
                child: Row(
                  children: [
                    const Icon(AppIcons.fileExport, size: 20),
                    const SizedBox(width: 12),
                    Flexible(child: Text(loc.expensesExportCsv)),
                  ],
                ),
              ),
              PopupMenuItem(
                key: const Key('expenses_export_pdf'),
                value: _ExpensesMenuAction.pdf,
                child: Row(
                  children: [
                    const Icon(AppIcons.fileExport, size: 20),
                    const SizedBox(width: 12),
                    Flexible(child: Text(loc.expensesExportPdf)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(child: ExpensesDashboard()),
          ...expenseListAsync.when(
            loading: () => const [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: AppLoading.spinner()),
              ),
            ],
            error: (error, stack) => [
              SliverFillRemaining(
                hasScrollBody: false,
                child: AppErrorState(
                  message: loc.expensesError,
                  retryLabel: loc.expensesRetry,
                  onRetry: () => ref.invalidate(expenseListProvider),
                ),
              ),
            ],
            data: (expenses) {
              if (expenses.isEmpty) {
                return [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24.0),
                      child: AppEmptyState.mascot(
                        title: loc.expensesEmpty,
                        description: loc.expensesEmptyCallToAction,
                        mascotSemanticLabel: loc.momoEmptyExpenses,
                      ),
                    ),
                  ),
                ];
              }

              return [
                SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final expense = expenses[index];
                    final catName = categories
                        .where((c) => c.id == expense.categoryId)
                        .firstOrNull
                        ?.name;
                    final subtitleParts = <String>[];
                    if (catName != null) {
                      subtitleParts.add(catName);
                    }
                    if (expense.notes != null && expense.notes!.isNotEmpty) {
                      subtitleParts.add(expense.notes!);
                    }
                    subtitleParts.add(
                      expense.occurredOn.toIso8601String().substring(0, 10),
                    );

                    return Dismissible(
                      key: ValueKey(expense.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: Theme.of(context).colorScheme.error,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 16.0),
                        child: Icon(
                          AppIcons.delete,
                          color: Theme.of(context).colorScheme.onError,
                        ),
                      ),
                      confirmDismiss: (direction) async {
                        return await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: Text(loc.expensesDeleteConfirmTitle),
                                content: Text(loc.expensesDeleteConfirmBody),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(false),
                                    child: Text(loc.commonCancel),
                                  ),
                                  ElevatedButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(true),
                                    child: Text(loc.commonDelete),
                                  ),
                                ],
                              ),
                            ) ??
                            false;
                      },
                      onDismissed: (direction) async {
                        final ticket = await ref
                            .read(expenseListProvider(currentMonth).notifier)
                            .removeExpense(expense.id);
                        if (ticket != null && context.mounted) {
                          AppUndoSnackBar.show(
                            context,
                            message: loc.expenseDeleted,
                            onUndo: () {
                              ref
                                  .read(
                                    expenseListProvider(currentMonth).notifier,
                                  )
                                  .undoRemoveExpense(ticket);
                            },
                          );
                        }
                      },
                      child: ListTile(
                        title: Text(
                          expense.description != null &&
                                  expense.description!.isNotEmpty
                              ? '${expense.description!} — ${expense.amount.formatPtBr()}'
                              : expense.amount.formatPtBr(),
                        ),
                        subtitle: Text(subtitleParts.join(' • ')),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (expense.purchaseId != null)
                              IconButton(
                                icon: const Icon(AppIcons.purchase),
                                tooltip: loc.expensesViewPurchaseTooltip,
                                onPressed: () => context.push('/compras'),
                              ),
                            if (expense.billId != null)
                              IconButton(
                                icon: const Icon(AppIcons.bill),
                                tooltip: loc.expensesViewBillTooltip,
                                onPressed: () => context.push('/contas'),
                              ),
                          ],
                        ),
                        onTap: () async {
                          final result = await context.push(
                            '/despesas/nova',
                            extra: expense,
                          );
                          if (result is TrashTicket && context.mounted) {
                            AppUndoSnackBar.show(
                              context,
                              message: loc.expenseDeleted,
                              onUndo: () {
                                ref
                                    .read(
                                      expenseListProvider(currentMonth)
                                          .notifier,
                                    )
                                    .undoRemoveExpense(result);
                              },
                            );
                          }
                          ref.invalidate(expenseListProvider(currentMonth));
                          ref.invalidate(
                            dashboardSummaryProvider(currentMonth),
                          );
                        },
                      ),
                    );
                  }, childCount: expenses.length),
                ),
              ];
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await context.push('/despesas/nova');
          ref.invalidate(expenseListProvider(currentMonth));
          ref.invalidate(dashboardSummaryProvider(currentMonth));
        },
        tooltip: loc.expenseQuickAddTitle,
        child: const Icon(AppIcons.add),
      ),
    );
  }
}

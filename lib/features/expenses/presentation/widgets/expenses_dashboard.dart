import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/design_system/components/app_loading.dart';
import 'package:my_sweet_home/design_system/components/soft_progress_bar.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';
import 'package:my_sweet_home/design_system/theme/app_semantic_colors.dart';
import 'package:my_sweet_home/design_system/theme/spacing.dart';
import 'package:my_sweet_home/features/expenses/data/expense_providers.dart';
import 'package:my_sweet_home/core/time/year_month.dart';
import 'package:my_sweet_home/features/expenses/domain/policies/budget_alert_policy.dart';
import 'package:my_sweet_home/features/expenses/domain/policies/forecast_policy.dart';
import 'package:my_sweet_home/features/expenses/presentation/providers/current_month_provider.dart';
import 'package:my_sweet_home/features/expenses/presentation/providers/dashboard_provider.dart';

class ExpensesDashboard extends ConsumerWidget {
  const ExpensesDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = AppLocalizations.of(context);
    final selectedMonth = ref.watch(selectedYearMonthProvider);
    final YearMonth currentMonth =
        selectedMonth ?? ref.watch(currentMonthProvider);
    final summaryAsync = ref.watch(dashboardSummaryProvider(currentMonth));
    final categories =
        ref.watch(expenseCategoriesProvider).asData?.value ?? const [];

    return summaryAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(Spacing.md),
        child: AppLoading.card(),
      ),
      error: (error, stack) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(loc.expensesError),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: () =>
                  ref.invalidate(dashboardSummaryProvider(currentMonth)),
              child: Text(loc.expensesRetry),
            ),
          ],
        ),
      ),
      data: (summary) {
        if (summary == null ||
            (summary.actual == Money.zero && summary.budget == null)) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(loc.expensesEmptyCallToAction),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    ElevatedButton(
                      onPressed: () => context.push('/despesas/nova'),
                      child: Text(loc.expensesLaunchFirst),
                    ),
                    OutlinedButton(
                      onPressed: () async {
                        await context.push('/orcamento');
                        ref.invalidate(dashboardSummaryProvider(currentMonth));
                        ref.invalidate(currentMonthProvider);
                      },
                      child: Text(loc.expensesSetBudget),
                    ),
                  ],
                ),
              ],
            ),
          );
        }

        final actual = summary.actual;
        final budget = summary.budget;
        final remaining = summary.remaining;

        return Card(
          margin: const EdgeInsets.all(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (budget != null) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          loc.expensesBudgetSet(budget.formatPtBr()),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(AppIcons.edit),
                        tooltip: loc.expensesEditBudget,
                        onPressed: () async {
                          await context.push('/orcamento');
                          ref.invalidate(
                            dashboardSummaryProvider(currentMonth),
                          );
                          ref.invalidate(currentMonthProvider);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    loc.expensesTotal(actual.formatPtBr()),
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  if (remaining != null) ...[
                    if (remaining.cents < 0)
                      Text(
                        loc.expensesOverBudget(
                          Money(remaining.cents.abs()).formatPtBr(),
                        ),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      )
                    else
                      Text(
                        loc.expensesRemaining(remaining.formatPtBr()),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                  ],
                ] else ...[
                  Text(
                    loc.expensesTotal(actual.formatPtBr()),
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(loc.expensesNoBudgetInvite),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: () async {
                      await context.push('/orcamento');
                      ref.invalidate(dashboardSummaryProvider(currentMonth));
                    },
                    child: Text(loc.expensesSetBudget),
                  ),
                ],

                if (budget != null && budget.cents > 0) ...[
                  const SizedBox(height: Spacing.md),
                  ExcludeSemantics(
                    child: SoftProgressBar(
                      value: (actual.cents / budget.cents).clamp(0.0, 1.0),
                      height: 12,
                      backgroundColor: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                      color: remaining != null && remaining.cents < 0
                          ? Theme.of(context).colorScheme.error
                          : context.semanticColors.success,
                    ),
                  ),
                ],

                if (summary.byCategory.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  ExpansionTile(
                    title: Text(loc.expensesByCategoryTitle),
                    children: summary.byCategory.map((slice) {
                      final percent = actual.cents > 0
                          ? ((slice.actual.cents / actual.cents) * 100)
                                .toStringAsFixed(1)
                          : '0.0';
                      final catName =
                          categories
                              .where((c) => c.id == slice.categoryId)
                              .firstOrNull
                              ?.name ??
                          slice.categoryId.value;
                      return Semantics(
                        label: loc.expensesChartCategoryAlt(
                          catName,
                          slice.actual.formatPtBr(),
                          percent,
                        ),
                        child: ListTile(
                          title: Text(catName),
                          trailing: Text(
                            '${slice.actual.formatPtBr()} ($percent%)',
                          ),
                          dense: true,
                        ),
                      );
                    }).toList(),
                  ),
                ],

                const SizedBox(height: 16),

                ...() {
                  final alert = const DefaultBudgetAlertPolicy().evaluate(
                    summary: summary,
                    category: null,
                    alreadyFiredThresholds: const {},
                  );
                  if (alert == null) return const <Widget>[];
                  return <Widget>[
                    Container(
                      key: Key('budget_alert_${alert.threshold}'),
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: alert.threshold >= 100
                            ? Theme.of(context).colorScheme.errorContainer
                            : Theme.of(context).colorScheme.tertiaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${alert.threshold}% do orçamento atingido',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ];
                }(),

                ...() {
                  final forecast = const DefaultForecastPolicy().project(
                    summary: summary,
                    pendingRecurring: Money.zero,
                    historicAverage: const {},
                  );
                  return switch (forecast) {
                    NoBasis() => <Widget>[
                      Text(
                        loc.expensesForecastNoHistory,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      Text(
                        loc.expensesForecastExplanation,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    Projected(:final total) => <Widget>[
                      Text(
                        loc.expensesForecastTitle,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      Text(loc.expensesForecastAmount(total.formatPtBr())),
                    ],
                  };
                }(),
              ],
            ),
          ),
        );
      },
    );
  }
}

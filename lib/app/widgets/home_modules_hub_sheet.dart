import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';
import 'package:my_sweet_home/design_system/theme/spacing.dart';

/// Modal bottom sheet exposing household feature modules outside Settings.
class HomeModulesHubSheet extends StatelessWidget {
  const HomeModulesHubSheet({super.key, this.onCustomizeDashboard});

  final VoidCallback? onCustomizeDashboard;

  static Future<void> show(
    BuildContext context, {
    VoidCallback? onCustomizeDashboard,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) =>
          HomeModulesHubSheet(onCustomizeDashboard: onCustomizeDashboard),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    final items = <_HubModule>[
      _HubModule(
        key: const Key('hub_recipes_tile'),
        icon: AppIcons.recipes,
        title: l10n.recipesTitle,
        subtitle: l10n.settingsRecipesSubtitle,
        route: '/receitas',
      ),
      _HubModule(
        key: const Key('hub_stock_tile'),
        icon: AppIcons.stock,
        title: l10n.settingsStockTitle,
        subtitle: l10n.settingsStockSubtitle,
        route: '/estoque',
      ),
      _HubModule(
        key: const Key('hub_products_tile'),
        icon: AppIcons.product,
        title: l10n.settingsProductsTitle,
        subtitle: l10n.settingsProductsSubtitle,
        route: '/produtos',
      ),
      _HubModule(
        key: const Key('hub_economy_tile'),
        icon: AppIcons.economy,
        title: l10n.economyTitle,
        subtitle: l10n.settingsEconomySubtitle,
        route: '/economia',
      ),
      _HubModule(
        key: const Key('hub_checklist_tile'),
        icon: AppIcons.checklist,
        title: l10n.settingsChecklistTitle,
        subtitle: l10n.settingsChecklistSubtitle,
        route: '/checklist',
      ),
      _HubModule(
        key: const Key('hub_suggestions_tile'),
        icon: AppIcons.tasks,
        title: l10n.settingsSuggestionsTitle,
        subtitle: l10n.settingsSuggestionsSubtitle,
        route: '/tarefas/sugestoes',
      ),
      _HubModule(
        key: const Key('hub_household_tile'),
        icon: AppIcons.household,
        title: l10n.householdTitle,
        subtitle: l10n.householdSubtitle,
        route: '/ajustes/casa',
      ),
      _HubModule(
        key: const Key('hub_search_tile'),
        icon: AppIcons.search,
        title: l10n.searchGlobalTitle,
        subtitle: l10n.dashboardSearchTooltip,
        route: '/busca',
      ),
    ];

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Spacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.settingsSectionModules,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: Spacing.sm),
            for (final item in items)
              ListTile(
                key: item.key,
                minVerticalPadding: Spacing.sm,
                leading: Icon(item.icon, color: theme.colorScheme.primary),
                title: Text(item.title),
                subtitle: Text(item.subtitle),
                onTap: () {
                  Navigator.of(context).pop();
                  context.push(item.route);
                },
              ),
            if (onCustomizeDashboard != null) ...[
              const Divider(),
              ListTile(
                key: const Key('hub_customize_dashboard_tile'),
                leading: Icon(
                  AppIcons.customizeDashboard,
                  color: theme.colorScheme.primary,
                ),
                title: Text(l10n.customizeDashboardAction),
                onTap: () {
                  Navigator.of(context).pop();
                  onCustomizeDashboard!();
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HubModule {
  const _HubModule({
    required this.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.route,
  });

  final Key key;
  final IconData icon;
  final String title;
  final String subtitle;
  final String route;
}

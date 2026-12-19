import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/design_system/components/app_button.dart';
import 'package:my_sweet_home/design_system/components/app_card.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';
import 'package:my_sweet_home/design_system/theme/spacing.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/presentation/providers/household_providers.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_failure_formatter.dart';

/// Responsive grid/stack of quick household sync actions.
class HouseholdQuickActions extends StatelessWidget {
  const HouseholdQuickActions({
    super.key,
    required this.l10n,
    required this.syncing,
    required this.onSyncNow,
    required this.onInviteDevice,
    required this.onGenerateBundle,
    required this.onImportBundle,
  });

  static const double compactBreakpoint = 320.0;

  final AppLocalizations? l10n;
  final bool syncing;
  final VoidCallback onSyncNow;
  final VoidCallback onInviteDevice;
  final VoidCallback onGenerateBundle;
  final VoidCallback onImportBundle;

  @override
  Widget build(BuildContext context) {
    final buttons = [
      AppButton.primary(
        key: const Key('sync_now_button'),
        label: syncing
            ? (l10n?.householdSyncing ?? 'Sincronizando...')
            : (l10n?.householdSyncNowButton ?? 'Sincronizar agora'),
        icon: const Icon(AppIcons.sync),
        onPressed: onSyncNow,
      ),
      AppButton.secondary(
        key: const Key('invite_device_button'),
        label: l10n?.householdInviteButton ?? 'Convidar aparelho',
        icon: const Icon(AppIcons.qrCode),
        onPressed: onInviteDevice,
      ),
      AppButton.secondary(
        key: const Key('generate_bundle_button'),
        label: l10n?.householdGenerateBundleButton ?? 'Gerar pacote',
        icon: const Icon(AppIcons.fileExport),
        onPressed: onGenerateBundle,
      ),
      AppButton.secondary(
        key: const Key('import_bundle_button'),
        label: l10n!.householdImportBundleButton,
        icon: const Icon(AppIcons.fileImport),
        onPressed: onImportBundle,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < compactBreakpoint) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < buttons.length; i++) ...[
                if (i > 0) const SizedBox(height: Spacing.sm),
                buttons[i],
              ],
            ],
          );
        }
        return Column(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: buttons[0]),
                  const SizedBox(width: Spacing.sm),
                  Expanded(child: buttons[1]),
                ],
              ),
            ),
            const SizedBox(height: Spacing.sm),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: buttons[2]),
                  const SizedBox(width: Spacing.sm),
                  Expanded(child: buttons[3]),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Toggle card for which household domains are replicated between devices.
class HouseholdAreasCard extends ConsumerWidget {
  const HouseholdAreasCard({
    super.key,
    required this.household,
    required this.l10n,
  });

  final Household household;
  final AppLocalizations l10n;

  Future<void> _updateArea(
    BuildContext context,
    WidgetRef ref,
    SyncArea area,
    bool enabled,
  ) async {
    final next = Set<SyncArea>.from(
      SyncArea.expandLegacyAreas(household.sharedAreas),
    );
    if (enabled) {
      next.add(area);
    } else {
      next.remove(area);
    }
    final result = await ref.read(setAreasUseCaseProvider).execute(next);
    if (result.isErr && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(formatHouseholdFailure(result.failureOrNull, l10n)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeAreas = SyncArea.expandLegacyAreas(household.sharedAreas);
    final entries = <(SyncArea, String)>[
      (SyncArea.shopping, l10n.householdAreaShopping),
      (SyncArea.checklist, l10n.householdAreaChecklist),
      (SyncArea.tasks, l10n.householdAreaTasks),
      (SyncArea.recipes, l10n.householdAreaRecipes),
      (SyncArea.stock, l10n.householdAreaStock),
      (SyncArea.bills, l10n.householdAreaBills),
      (SyncArea.expenses, l10n.householdAreaExpenses),
    ];
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.householdAreasTitle,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: Spacing.xs),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < entries.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                SwitchListTile(
                  key: Key('area_toggle_${entries[i].$1.name}'),
                  title: Text(entries[i].$2),
                  value: activeAreas.contains(entries[i].$1),
                  onChanged: (val) =>
                      _updateArea(context, ref, entries[i].$1, val),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: Spacing.xs),
        Text(
          l10n.householdAreasCatalogNote,
          key: const Key('area_catalog_note'),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

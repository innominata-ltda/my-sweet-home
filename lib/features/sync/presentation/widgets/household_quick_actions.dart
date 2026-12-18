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

  void _updateArea(WidgetRef ref, SyncArea area, bool enabled) {
    final next = Set<SyncArea>.from(household.sharedAreas);
    if (enabled) {
      next.add(area);
    } else {
      next.remove(area);
    }
    ref.read(householdRepositoryProvider).updateSharedAreas(next);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.householdAreasTitle,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: Spacing.xs),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              SwitchListTile(
                key: const Key('area_toggle_home'),
                title: Text(l10n.householdAreaHome),
                value: household.sharedAreas.contains(SyncArea.home),
                onChanged: (val) => _updateArea(ref, SyncArea.home, val),
              ),
              const Divider(height: 1),
              SwitchListTile(
                key: const Key('area_toggle_finance'),
                title: Text(l10n.householdAreaFinance),
                value: household.sharedAreas.contains(SyncArea.finance),
                onChanged: (val) => _updateArea(ref, SyncArea.finance, val),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

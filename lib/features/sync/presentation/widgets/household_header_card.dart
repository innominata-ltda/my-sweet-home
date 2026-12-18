import 'package:flutter/material.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/design_system/components/app_card.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';
import 'package:my_sweet_home/design_system/theme/spacing.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';

/// Displays the household title and its pending-changes sync status badge.
class HouseholdHeaderCard extends StatelessWidget {
  const HouseholdHeaderCard({
    super.key,
    required this.household,
    required this.hasPending,
    required this.l10n,
  });

  final Household household;
  final bool hasPending;
  final AppLocalizations? l10n;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = hasPending ? scheme.tertiaryContainer : scheme.primaryContainer;
    final fg = hasPending
        ? scheme.onTertiaryContainer
        : scheme.onPrimaryContainer;
    return AppCard(
      padding: const EdgeInsets.all(Spacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(AppIcons.household, size: 28),
              const SizedBox(width: Spacing.sm),
              Expanded(
                child: Text(
                  household.name,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.md),
          Container(
            key: const Key('sync_status_badge'),
            padding: const EdgeInsets.symmetric(
              horizontal: Spacing.md,
              vertical: Spacing.xs,
            ),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(Radius.full),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  hasPending ? AppIcons.syncConflict : AppIcons.check,
                  size: 16,
                  color: fg,
                ),
                const SizedBox(width: Spacing.xs),
                Flexible(
                  child: Text(
                    hasPending
                        ? (l10n?.householdOnlyThisDevice ??
                              'Mudanças só neste aparelho')
                        : (l10n?.householdAllSynced ?? 'Tudo sincronizado'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

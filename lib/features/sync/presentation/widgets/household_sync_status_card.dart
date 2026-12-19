import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/design_system/components/app_card.dart';
import 'package:my_sweet_home/design_system/components/app_loading.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';
import 'package:my_sweet_home/design_system/theme/spacing.dart';
import 'package:my_sweet_home/features/sync/domain/models/household_sync_status.dart';
import 'package:my_sweet_home/features/sync/presentation/providers/household_providers.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_failure_formatter.dart';

/// Displays live household sync progress, last summary by area, and retry UI.
class HouseholdSyncStatusCard extends ConsumerWidget {
  const HouseholdSyncStatusCard({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status =
        ref.watch(householdSyncStatusProvider).value ??
        const HouseholdSyncStatus();
    if (status.phase == HouseholdSyncPhase.idle &&
        status.lastSyncedAt == null &&
        status.lastError == null) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context);
    final Widget body;
    if (status.isSyncing) {
      body = _buildSyncing(context, status.phase, l10n);
    } else if (status.phase == HouseholdSyncPhase.error) {
      body = _buildError(context, status, l10n);
    } else {
      body = _buildSynced(context, status, l10n);
    }

    return Padding(
      padding: const EdgeInsets.only(top: Spacing.md),
      child: AppCard(
        key: const Key('household_sync_status_card'),
        padding: const EdgeInsets.all(Spacing.md),
        child: body,
      ),
    );
  }

  Widget _buildSyncing(
    BuildContext context,
    HouseholdSyncPhase phase,
    AppLocalizations l10n,
  ) {
    final label = switch (phase) {
      HouseholdSyncPhase.sending => l10n.householdSyncPhaseSending,
      HouseholdSyncPhase.receiving => l10n.householdSyncPhaseReceiving,
      _ => l10n.householdSyncPhaseConnecting,
    };
    return Row(
      children: [
        const AppLoading.spinner(size: 16),
        const SizedBox(width: Spacing.sm),
        Expanded(
          child: Text(
            label,
            key: const Key('household_sync_phase_label'),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }

  Widget _buildSynced(
    BuildContext context,
    HouseholdSyncStatus status,
    AppLocalizations l10n,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final sentByArea = groupSyncCountsByArea(status.sentByTable);
    final appliedByArea = groupSyncCountsByArea(status.appliedByTable);
    final timestamp = status.lastSyncedAt;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(AppIcons.check, size: 18, color: scheme.primary),
            const SizedBox(width: Spacing.sm),
            Expanded(
              child: Text(
                timestamp != null
                    ? l10n.householdSyncLastSyncedAt(_formatTime(timestamp))
                    : l10n.householdAllSynced,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: Spacing.xs),
        if (sentByArea.isNotEmpty)
          Text(
            l10n.householdSyncSummarySent(_formatAreas(sentByArea, l10n)),
            key: const Key('household_sync_summary_sent'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        if (appliedByArea.isNotEmpty)
          Text(
            l10n.householdSyncSummaryReceived(
              _formatAreas(appliedByArea, l10n),
            ),
            key: const Key('household_sync_summary_received'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        if (sentByArea.isEmpty && appliedByArea.isEmpty)
          Text(
            l10n.householdSyncSummaryNoChanges,
            key: const Key('household_sync_summary_empty'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }

  Widget _buildError(
    BuildContext context,
    HouseholdSyncStatus status,
    AppLocalizations l10n,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(AppIcons.warning, size: 18, color: scheme.error),
            const SizedBox(width: Spacing.sm),
            Expanded(
              child: Text(
                formatHouseholdFailure(status.lastError, l10n),
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: scheme.error),
              ),
            ),
          ],
        ),
        const SizedBox(height: Spacing.xs),
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton(
            key: const Key('household_sync_retry_button'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(Spacing.touchTarget, Spacing.touchTarget),
            ),
            onPressed: onRetry,
            child: Text(l10n.householdSyncRetryButton),
          ),
        ),
      ],
    );
  }

  static String _formatTime(DateTime timestamp) {
    final local = timestamp.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  static String _formatAreas(
    Map<SyncSummaryArea, int> areas,
    AppLocalizations l10n,
  ) {
    return areas.entries
        .map((e) => '${e.value} ${_areaLabel(e.key, l10n).toLowerCase()}')
        .join(', ');
  }

  static String _areaLabel(SyncSummaryArea area, AppLocalizations l10n) =>
      switch (area) {
        SyncSummaryArea.shopping => l10n.navShopping,
        SyncSummaryArea.checklist => l10n.checklistTitle,
        SyncSummaryArea.tasks => l10n.navTasks,
        SyncSummaryArea.bills => l10n.navBills,
        SyncSummaryArea.expenses => l10n.navExpenses,
        SyncSummaryArea.recipes => l10n.recipesTitle,
        SyncSummaryArea.stock => l10n.stockTitle,
        SyncSummaryArea.products => l10n.productsTitle,
        SyncSummaryArea.prices => l10n.pricesTitle,
        SyncSummaryArea.other => l10n.householdSyncAreaOther,
      };
}

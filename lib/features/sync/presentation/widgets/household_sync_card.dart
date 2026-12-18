import 'package:flutter/material.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/design_system/components/app_card.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';
import 'package:my_sweet_home/design_system/theme/spacing.dart';

/// Controls cloud sync, Google Drive folder linking/sharing, and calendar owner.
class HouseholdSyncCard extends StatelessWidget {
  const HouseholdSyncCard({
    super.key,
    required this.l10n,
    required this.remoteSyncEnabled,
    required this.remoteSyncFolderId,
    required this.calendarOwner,
    required this.onToggleRemoteSync,
    required this.onShareDriveFolder,
    required this.onLinkDriveFolder,
    required this.onToggleCalendarOwner,
  });

  final AppLocalizations l10n;
  final bool remoteSyncEnabled;
  final String? remoteSyncFolderId;
  final bool calendarOwner;
  final ValueChanged<bool> onToggleRemoteSync;
  final VoidCallback onShareDriveFolder;
  final VoidCallback onLinkDriveFolder;
  final ValueChanged<bool> onToggleCalendarOwner;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          SwitchListTile(
            key: const Key('household_sync_remote_switch'),
            secondary: const Icon(AppIcons.sync),
            title: Text(l10n.householdCloudSyncTitle),
            subtitle: Text(l10n.householdCloudSyncSubtitle),
            value: remoteSyncEnabled,
            onChanged: onToggleRemoteSync,
          ),
          if (remoteSyncEnabled) ...[
            const Divider(height: 1),
            Padding(
              key: const Key('household_drive_folder_tile'),
              padding: const EdgeInsets.all(Spacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        AppIcons.cloudBackup,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: Spacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.householdDriveFolderTitle,
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                            const SizedBox(height: Spacing.xs),
                            Text(
                              remoteSyncFolderId != null
                                  ? l10n.householdDriveFolderLinked(
                                      remoteSyncFolderId!,
                                    )
                                  : l10n.householdDriveFolderUnlinked,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Spacing.sm),
                  Wrap(
                    spacing: Spacing.sm,
                    runSpacing: Spacing.xs,
                    children: [
                      OutlinedButton(
                        key: const Key('household_drive_share_button'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(
                            Spacing.touchTarget,
                            Spacing.touchTarget,
                          ),
                        ),
                        onPressed: onShareDriveFolder,
                        child: Text(l10n.householdDriveShareButton),
                      ),
                      TextButton(
                        key: const Key('household_drive_link_button'),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(
                            Spacing.touchTarget,
                            Spacing.touchTarget,
                          ),
                        ),
                        onPressed: onLinkDriveFolder,
                        child: Text(l10n.householdDriveLinkButton),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const Divider(height: 1),
          SwitchListTile(
            key: const Key('calendar_owner_switch'),
            secondary: const Icon(AppIcons.calendar),
            title: Text(l10n.householdCalendarLocalTitle),
            subtitle: Text(l10n.householdCalendarLocalSubtitle),
            value: calendarOwner,
            onChanged: onToggleCalendarOwner,
          ),
        ],
      ),
    );
  }
}

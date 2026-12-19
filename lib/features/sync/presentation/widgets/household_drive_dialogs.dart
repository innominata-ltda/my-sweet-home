import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/settings/settings_providers.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_failure_formatter.dart';

/// Prompts for an email address and shares the household Drive sync folder.
Future<void> showShareDriveFolderDialog({
  required BuildContext context,
  required WidgetRef ref,
  required String? currentFolderId,
  required ValueChanged<String> onFolderIdUpdated,
}) async {
  final l10n = AppLocalizations.of(context);
  final controller = TextEditingController();
  final email = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.householdDriveShareTitle),
      content: TextField(
        key: const Key('household_drive_email_field'),
        controller: controller,
        keyboardType: TextInputType.emailAddress,
        decoration: InputDecoration(labelText: l10n.householdDriveEmailLabel),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          key: const Key('household_drive_share_confirm'),
          onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
          child: Text(l10n.householdDriveShareButton),
        ),
      ],
    ),
  );
  if (email == null || email.isEmpty || !context.mounted) return;

  final cloudPort = ref.read(cloudStoragePortProvider);
  final settings = ref.read(settingsRepositoryProvider);
  var folderId = currentFolderId;
  if (folderId == null || folderId.isEmpty) {
    final folderRes = await cloudPort.ensureSyncFolder();
    if (folderRes.isErr) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              formatHouseholdFailure(folderRes.failureOrNull, l10n),
            ),
          ),
        );
      }
      return;
    }
    folderId = folderRes.valueOrNull!;
    await settings.setRemoteSyncFolderId(folderId);
    onFolderIdUpdated(folderId);
  }

  final shareRes = await cloudPort.shareFolderWithEmail(
    folderId: folderId,
    email: email,
  );
  if (!context.mounted) return;
  if (shareRes.isErr) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(formatHouseholdFailure(shareRes.failureOrNull, l10n)),
      ),
    );
    return;
  }
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(l10n.householdDriveSharedSuccess(email))),
  );
}

/// Prompts for a Google Drive folder URL or ID and stores it as the sync folder.
Future<void> showLinkDriveFolderDialog({
  required BuildContext context,
  required WidgetRef ref,
  required String? currentFolderId,
  required ValueChanged<String> onFolderIdUpdated,
}) async {
  final l10n = AppLocalizations.of(context);
  final controller = TextEditingController(text: currentFolderId ?? '');
  final raw = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.householdDriveLinkTitle),
      content: TextField(
        key: const Key('household_drive_folder_id_field'),
        controller: controller,
        decoration: InputDecoration(
          labelText: l10n.householdDriveFolderIdLabel,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          key: const Key('household_drive_link_confirm'),
          onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
          child: Text(l10n.commonConfirm),
        ),
      ],
    ),
  );
  if (raw == null || raw.isEmpty || !context.mounted) return;

  final folderId = extractDriveFolderId(raw);
  await ref.read(settingsRepositoryProvider).setRemoteSyncFolderId(folderId);
  onFolderIdUpdated(folderId);
  if (context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.householdDriveLinkedSuccess)));
  }
}

/// Extracts a Drive folder ID from either a full Drive URL or a raw ID string.
String extractDriveFolderId(String raw) {
  final match = RegExp(r'/folders/([a-zA-Z0-9_-]+)').firstMatch(raw);
  return match != null ? match.group(1)! : raw.trim();
}

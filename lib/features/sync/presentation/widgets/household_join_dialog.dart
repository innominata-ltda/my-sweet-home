import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/design_system/components/app_button.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';
import 'package:my_sweet_home/design_system/theme/spacing.dart';
import 'package:my_sweet_home/features/sync/presentation/qr_scanner_dialog.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_join_preview_flow.dart';

/// Opens the invite code / QR dialog and chains into [openHouseholdJoinPreview].
void showJoinHouseholdDialog({
  required BuildContext context,
  required WidgetRef ref,
  required AppLocalizations? l10n,
  String? initialInvite,
  required ValueChanged<String> onRemoteFolderUpdated,
  required VoidCallback onJoined,
}) {
  final loc = l10n ?? AppLocalizations.of(context);
  final inviteController = TextEditingController(text: initialInvite ?? '');
  final deviceNameController = TextEditingController(
    text: loc.householdDefaultDeviceName,
  );
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(loc.householdJoinDialogTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppButton.secondary(
              key: const Key('scan_qr_invite_button'),
              label: loc.householdScanQrButton,
              icon: const Icon(AppIcons.qrScanner),
              fullWidth: true,
              onPressed: () async {
                final scanned = await showDialog<String>(
                  context: ctx,
                  builder: (_) => const QrScannerDialog(),
                );
                if (scanned != null && scanned.isNotEmpty) {
                  inviteController.text = scanned;
                }
              },
            ),
            const SizedBox(height: Spacing.sm),
            TextField(
              key: const Key('join_invite_code_input'),
              controller: inviteController,
              decoration: InputDecoration(
                labelText: loc.householdInviteCodeLabel,
                hintText: loc.householdInviteCodeHint,
                suffixIcon: IconButton(
                  key: const Key('paste_invite_code_button'),
                  icon: const Icon(AppIcons.paste),
                  tooltip: loc.householdPasteCodeTooltip,
                  onPressed: () async {
                    final data = await Clipboard.getData('text/plain');
                    if (data?.text != null && data!.text!.isNotEmpty) {
                      inviteController.text = data.text!.trim();
                    }
                  },
                ),
              ),
            ),
            const SizedBox(height: Spacing.sm),
            TextField(
              key: const Key('join_device_name_input'),
              controller: deviceNameController,
              decoration: InputDecoration(
                labelText: loc.householdDeviceNameLabel,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(loc.commonCancel),
        ),
        FilledButton(
          key: const Key('confirm_join_preview_button'),
          onPressed: () async {
            final code = inviteController.text.trim();
            final deviceName = deviceNameController.text.trim();
            if (deviceName.isEmpty) return;
            Navigator.of(ctx).pop();
            await openHouseholdJoinPreview(
              context: context,
              ref: ref,
              loc: loc,
              code: code,
              deviceName: deviceName,
              onRemoteFolderUpdated: onRemoteFolderUpdated,
              onJoined: onJoined,
            );
          },
          child: Text(loc.commonContinue),
        ),
      ],
    ),
  );
}

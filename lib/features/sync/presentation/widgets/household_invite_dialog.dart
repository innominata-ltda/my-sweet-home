import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/settings/settings_providers.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';
import 'package:my_sweet_home/design_system/theme/spacing.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/ports/pairing_channel.dart';
import 'package:my_sweet_home/features/sync/presentation/providers/household_providers.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

/// Generates a pairing invite and opens the QR / SAS code share dialog.
Future<void> showInviteDeviceDialog({
  required BuildContext context,
  required WidgetRef ref,
  required Household household,
}) async {
  String? ip;
  int? port;
  try {
    port = ref.read(lanSyncTransportProvider).listeningPort;
    ip = await _findLocalIpAddress();
  } catch (_) {
    // LAN transport info is optional when generating a pairing invite.
  }

  Invite? invite;
  try {
    final channel = ref.read(pairingChannelProvider);
    final folderId = await ref
        .read(settingsRepositoryProvider)
        .getRemoteSyncFolderId();
    final res = await channel.openInvite(
      lanHost: ip,
      lanPort: port,
      remoteSyncFolderId: folderId,
    );
    if (res.isErr) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('${res.failureOrNull}')));
      }
      return;
    }
    invite = res.valueOrNull;
  } catch (_) {
    if (context.mounted) {
      final loc = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.householdInviteGenerateError)),
      );
    }
    return;
  }

  if (invite == null) {
    if (context.mounted) {
      final loc = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.householdInviteGenerateError)),
      );
    }
    return;
  }

  final qrData = invite.toQrString();
  final sasCode = invite.sasCode;
  if (!context.mounted) return;
  final loc = AppLocalizations.of(context);

  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const Key('pairing_invite_dialog'),
      title: Text(loc.householdInviteDialogTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              loc.householdInviteDialogPrompt,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: Spacing.md),
            Container(
              padding: const EdgeInsets.all(Spacing.sm),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SizedBox(
                width: 200,
                height: 200,
                child: QrImageView(
                  key: const Key('pairing_qr_image'),
                  data: qrData,
                  size: 200,
                  backgroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: Spacing.sm),
            SelectableText(
              qrData,
              key: const Key('pairing_invite_code'),
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: Spacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton.icon(
                  key: const Key('copy_invite_link_button'),
                  icon: const Icon(AppIcons.copy, size: 18),
                  label: Text(loc.householdCopyLinkButton),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: qrData));
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(content: Text(loc.householdInviteLinkCopied)),
                      );
                    }
                  },
                ),
                const SizedBox(width: Spacing.xs),
                TextButton.icon(
                  key: const Key('share_invite_link_button'),
                  icon: const Icon(AppIcons.share, size: 18),
                  label: Text(loc.householdBundleShareAction),
                  onPressed: () async {
                    try {
                      await SharePlus.instance.share(
                        ShareParams(text: qrData),
                      );
                    } catch (_) {}
                  },
                ),
              ],
            ),
            const SizedBox(height: Spacing.md),
            Text(loc.householdSasCodeLabel),
            Text(
              sasCode,
              key: const Key('pairing_sas_code'),
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 4,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(loc.commonClose),
        ),
      ],
    ),
  );
}

Future<String?> _findLocalIpAddress() async {
  try {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
    );
    for (final iface in interfaces) {
      for (final addr in iface.addresses) {
        if (!addr.isLoopback && addr.type == InternetAddressType.IPv4) {
          return addr.address;
        }
      }
    }
  } catch (_) {}
  return null;
}

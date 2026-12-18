import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/settings/settings_providers.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/ports/pairing_channel.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';
import 'package:my_sweet_home/features/sync/domain/sync_batch.dart';
import 'package:my_sweet_home/features/sync/presentation/join_preview.dart';
import 'package:my_sweet_home/features/sync/presentation/providers/household_providers.dart';

/// Parses an invite QR string, negotiates pairing, and shows [JoinPreviewDialog].
Future<void> openHouseholdJoinPreview({
  required BuildContext context,
  required WidgetRef ref,
  required AppLocalizations loc,
  required String code,
  required String deviceName,
  required ValueChanged<String> onRemoteFolderUpdated,
  required VoidCallback onJoined,
}) async {
  Invite invite;
  try {
    invite = Invite.fromQrString(code);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.householdInvalidInviteError)),
      );
    }
    return;
  }

  var sasCode = invite.sasCode;
  var householdKey = HouseholdKey(
    invite.publicKey.length == 32
        ? invite.publicKey
        : List.generate(32, (i) => (i + 7) & 0xff),
  );
  try {
    final channel = ref.read(pairingChannelProvider);
    final joinRes = await channel.join(invite);
    if (joinRes.isErr) {
      if (joinRes.failureOrNull is InviteExpiredFailure && context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('${joinRes.failureOrNull}')));
        return;
      }
    } else {
      final session = joinRes.valueOrNull!;
      sasCode = session.sasCode;
      if (invite.sealedKey != null) {
        final confirmRes = await channel.confirm(session, accepted: true);
        if (confirmRes.isOk) householdKey = confirmRes.valueOrNull!;
      }
    }
  } catch (_) {}

  final sharedAreas = parseInviteSharedAreas(invite.sharedAreas);
  if (invite.lanHost != null && invite.lanPort != null) {
    ref
        .read(lanSyncTransportProvider)
        .registerPeer(
          DiscoveredPeer(
            siteId: invite.hostSiteId ?? 'host_peer',
            name: invite.hostDeviceName,
            address: invite.lanHost!,
            port: invite.lanPort!,
          ),
        );
  }
  if (!context.mounted) return;
  final now = ref.read(clockProvider).nowUtc();
  await showDialog<void>(
    context: context,
    builder: (_) => JoinPreviewDialog(
      key: const Key('join_preview_dialog'),
      householdId: invite.householdId,
      householdName: invite.householdName,
      sharedAreas: sharedAreas,
      householdKey: householdKey,
      initialDeviceName: deviceName,
      sasCode: sasCode,
      useCase: ref.read(joinHouseholdUseCaseProvider),
      existingMembers: [
        if (invite.hostSiteId != null)
          Member(
            id: 'mem_${invite.hostSiteId}',
            householdId: invite.householdId,
            siteId: invite.hostSiteId!,
            name: invite.hostDeviceName ?? loc.householdHostDeviceFallback,
            joinedAt: now,
            lastSeenAt: now,
          ),
      ],
      onJoined: () {
        final folderId = invite.remoteSyncFolderId;
        if (folderId != null && folderId.isNotEmpty) {
          ref.read(settingsRepositoryProvider).setRemoteSyncFolderId(folderId);
          onRemoteFolderUpdated(folderId);
        }
        ref.invalidate(householdStreamProvider);
        try {
          ref.read(householdSyncCoordinatorProvider).syncNow();
        } catch (_) {
          try {
            ref.read(syncNowUseCaseProvider).execute();
          } catch (_) {}
        }
        onJoined();
      },
    ),
  );
}

/// Converts raw area names from an invite payload into [SyncArea] values.
Set<SyncArea> parseInviteSharedAreas(List<String>? raw) {
  final areas = <SyncArea>{SyncArea.catalog, SyncArea.home, SyncArea.finance};
  if (raw == null || raw.isEmpty) return areas;
  areas
    ..clear()
    ..add(SyncArea.catalog);
  for (final name in raw) {
    for (final area in SyncArea.values) {
      if (area.name == name) areas.add(area);
    }
  }
  return areas;
}

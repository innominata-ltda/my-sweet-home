import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/ports/pairing_channel.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';
import 'package:my_sweet_home/features/sync/domain/sync_batch.dart';
import 'package:my_sweet_home/features/sync/presentation/join_preview.dart';
import 'package:my_sweet_home/features/sync/presentation/providers/household_providers.dart';
import 'package:my_sweet_home/features/sync/presentation/widgets/household_failure_formatter.dart';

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
  final messenger = ScaffoldMessenger.maybeOf(context);
  Invite invite;
  try {
    invite = Invite.fromQrString(code);
  } catch (_) {
    if (context.mounted) {
      _showSnackBar(messenger, loc.householdInvalidInviteError);
    }
    return;
  }

  String? sasCode;
  HouseholdKey householdKey;
  try {
    final channel = ref.read(pairingChannelProvider);
    final joinRes = await channel.join(invite);
    if (joinRes.isErr) {
      if (context.mounted) {
        _showSnackBar(
          messenger,
          _formatJoinFailure(joinRes.failureOrNull, loc),
        );
      }
      return;
    }
    final session = joinRes.valueOrNull;
    if (session == null) {
      if (context.mounted) {
        _showSnackBar(messenger, formatHouseholdFailure(null, loc));
      }
      return;
    }
    sasCode = session.sasCode;
    if (invite.sealedKey != null) {
      final confirmRes = await channel.confirm(session, accepted: true);
      if (confirmRes.isErr || confirmRes.valueOrNull == null) {
        if (context.mounted) {
          _showSnackBar(
            messenger,
            _formatJoinFailure(confirmRes.failureOrNull, loc),
          );
        }
        return;
      }
      householdKey = confirmRes.valueOrNull!;
    } else if (invite.publicKey.length == 32) {
      householdKey = HouseholdKey(invite.publicKey);
    } else {
      final failure = ValidationFailure(
        fields: {'publicKey': loc.householdInvalidInviteError},
      );
      if (context.mounted) {
        _showSnackBar(messenger, formatHouseholdFailure(failure, loc));
      }
      return;
    }
  } catch (_) {
    if (context.mounted) {
      _showSnackBar(messenger, loc.householdErrorGeneric);
    }
    return;
  }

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
        unawaited(_runPostJoinSync(ref: ref, loc: loc, messenger: messenger));
        onJoined();
      },
    ),
  );
}

void _showSnackBar(ScaffoldMessengerState? messenger, String message) {
  if (messenger == null || !messenger.mounted) return;
  messenger.showSnackBar(SnackBar(content: Text(message)));
}

String _formatJoinFailure(Failure? failure, AppLocalizations loc) {
  if (failure is InviteExpiredFailure) return loc.householdErrorInviteExpired;
  return formatHouseholdFailure(failure, loc);
}

Future<void> _runPostJoinSync({
  required WidgetRef ref,
  required AppLocalizations loc,
  required ScaffoldMessengerState? messenger,
}) async {
  try {
    Future<Result<SyncReport, Failure>> syncFuture;
    try {
      syncFuture = ref.read(householdSyncCoordinatorProvider).syncNow();
    } catch (_) {
      syncFuture = ref.read(syncNowUseCaseProvider).execute();
    }
    final result = await syncFuture;
    if (result.isErr) {
      _showSnackBar(
        messenger,
        loc.householdSyncFailure(
          formatHouseholdFailure(result.failureOrNull, loc),
        ),
      );
    }
  } catch (e) {
    _showSnackBar(messenger, loc.householdSyncUnexpectedError('$e'));
  }
}

/// Converts raw area names from an invite payload into granular [SyncArea] values.
Set<SyncArea> parseInviteSharedAreas(List<String>? raw) {
  final defaults = <SyncArea>{SyncArea.catalog, ...SyncArea.functionalAreas};
  if (raw == null || raw.isEmpty) return defaults;
  final parsed = <SyncArea>{};
  for (final name in raw) {
    final trimmed = name.trim();
    for (final area in SyncArea.values) {
      if (area.name == trimmed) parsed.add(area);
    }
  }
  final expanded = SyncArea.expandLegacyAreas(parsed);
  if (!expanded.any(SyncArea.functionalAreas.contains)) return defaults;
  return {...expanded, SyncArea.catalog};
}

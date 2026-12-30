library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:my_sweet_home/core/diagnostics/diagnostic_log_port.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/settings/settings_repository.dart';
import 'package:my_sweet_home/core/storage/cloud_storage_port.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/core/sync/domain/version_vector.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/data/sync/batch_applier.dart';
import 'package:my_sweet_home/data/sync/change_source.dart';
import 'package:my_sweet_home/data/sync/sync_batch_factory.dart';
import 'package:my_sweet_home/data/sync/sync_table_registry_impl.dart';
import 'package:my_sweet_home/data/sync/tombstones.dart';
import 'package:my_sweet_home/features/sync/data/applied_bundle_ledger.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/models/household_sync_status.dart';
import 'package:my_sweet_home/features/sync/domain/ports/household_key_store.dart';
import 'package:my_sweet_home/features/sync/domain/ports/household_repository.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_batch_codec.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';

/// Async remote synchronization transport for household via user's cloud
/// (ADR-0011, RF-127, RN-333, CA-8.1, CA-8.2, T-17).
///
/// Uses a mailbox folder (store-and-forward) in user's cloud (Drive/iCloud),
/// com payloads criptografados de ponta a ponta com AES-256-GCM usando a chave da casa.
///
/// **RN-333 / CA-8.1:** No cloud request is performed if consent
/// `household_sync_remote` is denied or not granted.
class RemoteSyncTransport implements SyncTransportPort {
  static const int maxConcurrentDownloads = 3;

  final HouseholdRepository householdRepository;
  final HouseholdKeyStore keyStore;
  final ChangeSource changeSource;
  final TombstoneStore tombstoneStore;
  final SyncBatchCodec codec;
  final BatchApplier batchApplier;
  final SyncBatchFactory? batchFactory;
  final AppliedBundleLedger? appliedBundleLedger;
  final DiagnosticLogPort? diagnosticLog;
  final SettingsRepository settingsRepository;
  final CloudStoragePort cloudStoragePort;
  final Clock clock;

  RemoteSyncTransport({
    required this.householdRepository,
    required this.keyStore,
    required this.changeSource,
    required this.tombstoneStore,
    required this.codec,
    required this.batchApplier,
    this.batchFactory,
    this.appliedBundleLedger,
    this.diagnosticLog,
    required this.settingsRepository,
    required this.cloudStoragePort,
    required this.clock,
  });

  final SyncTableRegistry _registry = SyncTableRegistryImpl();

  static String _ledgerKey(String fileName) => 'remote:$fileName';

  Future<List<RowTombstone>> _sharedTombstones(
    Household household, [
    VersionVector? peerVector,
  ]) async {
    final effectiveAreas = SyncTableRegistryImpl.effectiveAreas(
      household.sharedAreas,
    );
    final all = await tombstoneStore.getAllTombstones();
    return all.where((t) {
      if (!SyncTableRegistryImpl.isTableInAreas(
        _registry,
        t.table,
        effectiveAreas,
      )) {
        return false;
      }
      return peerVector == null || !peerVector.covers(t.hlc);
    }).toList();
  }

  Future<String?> _resolveLocalMemberName(Household household) async {
    final membersRes = await householdRepository.getMembers();
    final members = membersRes.valueOrNull ?? const [];
    for (final m in members) {
      if (m.siteId == household.localSiteId && m.name.isNotEmpty) {
        return m.name;
      }
    }
    return null;
  }

  Future<void> _recordDiagnostic(
    String origin,
    Object error,
    StackTrace stack, {
    DiagnosticLevel level = DiagnosticLevel.warning,
  }) async {
    try {
      await diagnosticLog?.record(
        DiagnosticEntry.fromError(
          atUtc: clock.nowUtc(),
          level: level,
          origin: origin,
          error: error,
          stack: stack,
        ),
      );
    } catch (_) {}
  }

  Future<void> _pruneSupersededBatches({
    required List<String> files,
    required String ownPrefix,
    required String uploadedFileName,
    required String? folderId,
  }) async {
    for (final fileName in files) {
      if (!fileName.startsWith(ownPrefix) ||
          !fileName.endsWith('.syncbatch') ||
          fileName == uploadedFileName) {
        continue;
      }
      final delRes = await cloudStoragePort.deleteBackup(
        fileName: fileName,
        folderId: folderId,
      );
      if (delRes.isErr) {
        await _recordDiagnostic(
          'sync.remote.prune',
          delRes.failureOrNull!,
          StackTrace.current,
        );
      }
    }
  }

  @override
  Future<Result<void, Failure>> start() async {
    // Async cloud transport does not maintain persistent socket connections
    return const Ok(null);
  }

  @override
  Future<Result<void, Failure>> stop() async {
    return const Ok(null);
  }

  @override
  Stream<List<DiscoveredPeer>> watchPeers() => Stream.value(const []);

  @override
  Future<Result<SyncReport, Failure>> syncNow({
    SyncPhaseCallback? onPhaseChanged,
  }) async {
    // 1. Strict verification of prior consent (CA-8.1, RN-333)
    final isAllowed = await settingsRepository.isHouseholdSyncRemoteAllowed();
    if (!isAllowed) {
      return const Err(PermissionFailure(permission: 'household_sync_remote'));
    }

    // 2. Verification of active household
    final householdRes = await householdRepository.getHousehold();
    final household = householdRes.valueOrNull;
    if (household == null) {
      return const Ok(SyncReport());
    }

    // 3. Obtain household AES-256 symmetric key
    final keyRes = await keyStore.read();
    final key = keyRes.valueOrNull;
    if (key == null) {
      return const Err(HouseholdFailure('Chave da casa ausente.'));
    }

    onPhaseChanged?.call(HouseholdSyncPhase.connecting);

    var sentCount = 0;
    var appliedCount = 0;
    var sentByTable = const <String, int>{};
    var appliedByTable = const <String, int>{};
    String? uploadedFileName;
    final folderId = await settingsRepository.getRemoteSyncFolderId();

    // 4. Send local changes to remote mailbox
    try {
      final SyncBatch localBatch;
      if (batchFactory != null) {
        final factoryRes = await batchFactory!.forRecipient(null);
        if (factoryRes.isErr) {
          await _recordDiagnostic(
            'sync.remote.batchFactory',
            factoryRes.failureOrNull!,
            StackTrace.current,
          );
        }
        localBatch =
            factoryRes.valueOrNull ??
            SyncBatch(
              householdId: household.id,
              fromSiteId: household.localSiteId,
              fromDeviceName: await _resolveLocalMemberName(household),
              senderVector: await changeSource.localVector(),
              changes:
                  (await changeSource.changesNotCoveredBy(
                    const VersionVector({}),
                    household.sharedAreas,
                  )).valueOrNull ??
                  [],
              purged: await _sharedTombstones(household),
            );
      } else {
        final changesRes = await changeSource.changesNotCoveredBy(
          const VersionVector({}),
          household.sharedAreas,
        );
        final changes = changesRes.valueOrNull ?? [];
        final tombstones = await _sharedTombstones(household);

        final localVector = await changeSource.localVector();
        localBatch = SyncBatch(
          householdId: household.id,
          fromSiteId: household.localSiteId,
          fromDeviceName: await _resolveLocalMemberName(household),
          senderVector: localVector,
          changes: changes,
          purged: tombstones,
        );
      }

      final hasChanges =
          localBatch.changes.isNotEmpty || localBatch.purged.isNotEmpty;
      final needsPresence =
          !hasChanges && !(await settingsRepository.isMemberAnnounced());

      if (hasChanges || needsPresence) {
        onPhaseChanged?.call(HouseholdSyncPhase.sending);
        final sealRes = await codec.seal(localBatch, key);
        if (sealRes.isErr) {
          return Err(sealRes.failureOrNull!);
        }
        final encryptedBytes = sealRes.valueOrNull!;
        final base64Payload = base64Encode(encryptedBytes);
        final fileName =
            'sync_${household.id}_${household.localSiteId}_${clock.nowUtc().millisecondsSinceEpoch}.syncbatch';

        final uploadRes = await cloudStoragePort.uploadBackup(
          fileName: fileName,
          encryptedContent: base64Payload,
          folderId: folderId,
        );

        if (uploadRes.isErr) {
          return Err(uploadRes.failureOrNull!);
        }
        uploadedFileName = fileName;
        sentCount = localBatch.changes.length + localBatch.purged.length;
        await settingsRepository.setMemberAnnounced(true);
        sentByTable = countBatchByTable(localBatch);
      }
    } catch (e, stack) {
      await _recordDiagnostic(
        'sync.remote.upload',
        e,
        stack,
        level: DiagnosticLevel.error,
      );
      return Err(
        StorageFailure(
          detail: 'Falha durante envio para armazenamento em nuvem: $e',
          cause: e,
        ),
      );
    }

    // 5. Download and apply changes from other household devices (CA-8.2)
    onPhaseChanged?.call(HouseholdSyncPhase.receiving);
    final contactedPeers = <String>{};
    Failure? firstFailure;
    try {
      final listRes = await cloudStoragePort.listBackups(folderId: folderId);
      if (listRes.isErr) {
        return Err(listRes.failureOrNull!);
      }

      final files = listRes.valueOrNull ?? [];
      final prefix = 'sync_${household.id}_';
      final ownInfix = '_${household.localSiteId}_';
      final ownPrefix = '$prefix${household.localSiteId}_';

      if (uploadedFileName != null) {
        await _pruneSupersededBatches(
          files: files,
          ownPrefix: ownPrefix,
          uploadedFileName: uploadedFileName,
          folderId: folderId,
        );
      }

      final pendingFiles = <String>[];
      for (final fileName in files) {
        if (!fileName.startsWith(prefix) || !fileName.endsWith('.syncbatch')) {
          continue;
        }
        if (fileName.contains(ownInfix)) {
          // Ignore own batch
          continue;
        }
        if (appliedBundleLedger != null &&
            await appliedBundleLedger!.contains(_ledgerKey(fileName))) {
          continue;
        }
        pendingFiles.add(fileName);
      }

      for (var i = 0; i < pendingFiles.length; i += maxConcurrentDownloads) {
        final end = math.min(i + maxConcurrentDownloads, pendingFiles.length);
        final chunk = pendingFiles.sublist(i, end);
        final downloads = await Future.wait(
          chunk.map((fileName) => _downloadFile(fileName, folderId)),
        );
        for (final item in downloads) {
          final downloadRes = item.result;
          if (downloadRes.isErr) {
            final failure = downloadRes.failureOrNull!;
            firstFailure ??= failure;
            await _recordDiagnostic(
              'sync.remote.download',
              failure,
              StackTrace.current,
            );
            continue;
          }
          final base64Content = downloadRes.valueOrNull!;
          try {
            final encryptedBytes = base64Decode(base64Content);
            final openRes = await codec.open(encryptedBytes, key);
            if (openRes.isErr) {
              final failure = openRes.failureOrNull!;
              firstFailure ??= failure;
              await _recordDiagnostic(
                'sync.remote.open',
                failure,
                StackTrace.current,
              );
              continue;
            }
            final remoteBatch = openRes.valueOrNull!;
            if (remoteBatch.householdId == household.id) {
              contactedPeers.add(remoteBatch.fromSiteId);
              if (remoteBatch.fromSiteId != household.localSiteId) {
                await householdRepository.upsertMember(
                  siteId: remoteBatch.fromSiteId,
                  deviceName:
                      (remoteBatch.fromDeviceName != null &&
                          remoteBatch.fromDeviceName!.isNotEmpty)
                      ? remoteBatch.fromDeviceName!
                      : 'Aparelho Conectado',
                  lastSeenAt: clock.nowUtc(),
                );
              }
              final applyRes = await batchApplier.apply(remoteBatch);
              if (applyRes.isOk) {
                appliedCount +=
                    remoteBatch.changes.length + remoteBatch.purged.length;
                appliedByTable = mergeTableCounts(
                  appliedByTable,
                  countBatchByTable(remoteBatch),
                );
                await appliedBundleLedger?.record(
                  _ledgerKey(item.fileName),
                  clock.nowUtc(),
                );
              } else {
                final failure = applyRes.failureOrNull!;
                firstFailure ??= failure;
                await _recordDiagnostic(
                  'sync.remote.apply',
                  failure,
                  StackTrace.current,
                );
              }
            }
          } catch (e, stack) {
            firstFailure ??= StorageFailure(
              detail: 'Remote batch processing failed: $e',
              cause: e,
            );
            await _recordDiagnostic('sync.remote.apply', e, stack);
          }
        }
      }
    } catch (e, stack) {
      await _recordDiagnostic(
        'sync.remote.sync',
        e,
        stack,
        level: DiagnosticLevel.error,
      );
      return Err(
        StorageFailure(
          detail: 'Falha durante sincronização remota: $e',
          cause: e,
        ),
      );
    }

    if (firstFailure != null) {
      return Err(firstFailure);
    }

    return Ok(
      SyncReport(
        sentChangesCount: sentCount,
        appliedChangesCount: appliedCount,
        peersContactedCount: contactedPeers.length,
        sentByTable: sentByTable,
        appliedByTable: appliedByTable,
      ),
    );
  }

  Future<({String fileName, Result<String, Failure> result})> _downloadFile(
    String fileName,
    String? folderId,
  ) async {
    try {
      final downloadRes = await cloudStoragePort.downloadBackup(
        fileName: fileName,
        folderId: folderId,
      );
      return (fileName: fileName, result: downloadRes);
    } catch (e) {
      return (
        fileName: fileName,
        result: Err<String, Failure>(
          StorageFailure(detail: 'Download failed: $e', cause: e),
        ),
      );
    }
  }
}

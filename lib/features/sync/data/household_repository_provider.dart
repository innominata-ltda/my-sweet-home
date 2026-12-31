import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/sync/domain/derived_data_rebuilder.dart';
import 'package:my_sweet_home/features/sync/domain/ports/household_backup_port.dart';
import 'package:my_sweet_home/core/config/security_limits.dart';
import 'package:my_sweet_home/core/diagnostics/diagnostic_log_port.dart';
import 'package:my_sweet_home/core/diagnostics/file_diagnostic_log.dart';
import 'package:path_provider/path_provider.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/core/sync/domain/sync_applied_event.dart';
import 'package:my_sweet_home/data/sync/batch_applier.dart';
import 'package:my_sweet_home/data/sync/change_capture.dart';
import 'package:my_sweet_home/data/sync/change_source.dart';
import 'package:my_sweet_home/data/sync/member_ack_store.dart';
import 'package:my_sweet_home/data/sync/sync_batch_factory.dart';
import 'package:my_sweet_home/data/sync/sync_table_registry_impl.dart';
import 'package:my_sweet_home/data/sync/tombstones.dart';
import 'package:my_sweet_home/features/sync/data/applied_bundle_ledger.dart';
import 'package:my_sweet_home/features/sync/data/bonsoir_lan_peer_discovery.dart';
import 'package:my_sweet_home/features/sync/data/bundle_sync_transport.dart';
import 'package:my_sweet_home/features/sync/data/calendar_owner_guard.dart';
import 'package:my_sweet_home/features/sync/data/composite_sync_transport.dart';
import 'package:my_sweet_home/features/sync/data/drift_household_repository.dart';
import 'package:my_sweet_home/features/sync/data/household_sync_coordinator.dart';
import 'package:my_sweet_home/features/sync/data/lan_sync_transport.dart';
import 'package:my_sweet_home/features/sync/data/remote_sync_transport.dart';
import 'package:my_sweet_home/features/sync/data/secure_household_key_store.dart';
import 'package:my_sweet_home/features/sync/data/sync_batch_codec_impl.dart';
import 'package:my_sweet_home/features/sync/data/x25519_pairing_channel.dart';
import 'package:my_sweet_home/features/sync/domain/lan_server_guard.dart';
import 'package:my_sweet_home/features/sync/domain/ports/household_key_store.dart';
import 'package:my_sweet_home/features/sync/domain/ports/household_repository.dart';
import 'package:my_sweet_home/features/sync/domain/ports/lan_peer_discovery_port.dart';
import 'package:my_sweet_home/features/sync/domain/ports/pairing_channel.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_batch_codec.dart';
import 'package:my_sweet_home/features/sync/domain/usecases/create_household_usecase.dart';
import 'package:my_sweet_home/features/sync/domain/usecases/join_household_usecase.dart';
import 'package:my_sweet_home/features/sync/domain/usecases/leave_household_usecase.dart';
import 'package:my_sweet_home/features/sync/domain/usecases/remove_member_usecase.dart';
import 'package:my_sweet_home/features/sync/domain/usecases/set_areas_usecase.dart';
import 'package:my_sweet_home/features/sync/domain/usecases/sync_now_usecase.dart';

final householdKeyStoreProvider = Provider<HouseholdKeyStore>((ref) {
  return SecureHouseholdKeyStore(storage: ref.watch(secureStorageProvider));
});

final syncBatchCodecProvider = Provider<SyncBatchCodec>((ref) {
  return SyncBatchCodecImpl();
});

final householdRepositoryProvider = Provider<HouseholdRepository>((ref) {
  final db = ref.watch(databaseProvider);
  final keyStore = ref.watch(householdKeyStoreProvider);
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  final clock = ref.watch(clockProvider);
  final idGen = ref.watch(idGeneratorProvider);

  return DriftHouseholdRepository(
    db: db,
    keyStore: keyStore,
    settingsRepository: settingsRepo,
    clock: clock,
    idGenerator: idGen,
  );
});

final derivedDataRebuildersProvider = Provider<List<DerivedDataRebuilder>>(
  (ref) => const [],
);

final batchApplierProvider = Provider<BatchApplier>((ref) {
  final db = ref.watch(databaseProvider);
  final clock = ref.watch(clockProvider);
  final registry = SyncTableRegistryImpl();

  return DriftBatchApplier(
    db: db,
    registry: registry,
    changeCapture: ChangeCapture(db: db, clock: clock),
    rebuilders: ref.watch(derivedDataRebuildersProvider),
    clock: clock,
  );
});

final syncAppliedEventsStreamProvider = StreamProvider<SyncAppliedEvent>((ref) {
  try {
    final applier = ref.watch(batchApplierProvider);
    return applier.onBatchApplied;
  } catch (_) {
    return const Stream.empty();
  }
});

final appliedBundleLedgerProvider = Provider<AppliedBundleLedger>((ref) {
  final db = ref.watch(databaseProvider);
  return AppliedBundleLedger(db);
});

final bundleSyncTransportProvider = Provider<BundleSyncTransport>((ref) {
  final db = ref.watch(databaseProvider);
  final clock = ref.watch(clockProvider);
  final repo = ref.watch(householdRepositoryProvider);
  final keyStore = ref.watch(householdKeyStoreProvider);
  final codec = ref.watch(syncBatchCodecProvider);
  final registry = SyncTableRegistryImpl();

  return BundleSyncTransport(
    householdRepository: repo,
    keyStore: keyStore,
    changeSource: DriftChangeSource(db: db, registry: registry),
    tombstoneStore: TombstoneStore(db: db, clock: clock),
    codec: codec,
    batchApplier: ref.watch(batchApplierProvider),
    batchFactory: ref.watch(syncBatchFactoryProvider),
    appliedBundleLedger: ref.watch(appliedBundleLedgerProvider),
    clock: clock,
  );
});

/// Lazily resolves the app support directory so [syncDiagnosticLogProvider]
/// remains synchronous while persisting bounded diagnostic logs on disk.
final class _LazyFileDiagnosticLog implements DiagnosticLogPort {
  _LazyFileDiagnosticLog({required this.limits});

  final SecurityLimits limits;
  Future<FileDiagnosticLog>? _logFuture;

  Future<FileDiagnosticLog> _resolve() {
    return _logFuture ??= getApplicationSupportDirectory().then(
      (dir) => FileDiagnosticLog(
        file: File('${dir.path}/diagnostics/sync.log'),
        limits: limits,
      ),
    );
  }

  @override
  Future<void> record(DiagnosticEntry entry) async =>
      (await _resolve()).record(entry);

  @override
  Future<List<DiagnosticEntry>> entries() async => (await _resolve()).entries();

  @override
  Future<void> wipe() async => (await _resolve()).wipe();
}

final syncDiagnosticLogProvider = Provider<DiagnosticLogPort?>((ref) {
  final limits = ref.watch(securityLimitsProvider);
  return _LazyFileDiagnosticLog(limits: limits);
});

final remoteSyncTransportProvider = Provider<RemoteSyncTransport>((ref) {
  final db = ref.watch(databaseProvider);
  final clock = ref.watch(clockProvider);
  final repo = ref.watch(householdRepositoryProvider);
  final keyStore = ref.watch(householdKeyStoreProvider);
  final codec = ref.watch(syncBatchCodecProvider);
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  final cloudStorage = ref.watch(silentCloudStoragePortProvider);
  final registry = SyncTableRegistryImpl();
  final changeSource = DriftChangeSource(db: db, registry: registry);
  final tombstoneStore = TombstoneStore(db: db, clock: clock);

  return RemoteSyncTransport(
    householdRepository: repo,
    keyStore: keyStore,
    changeSource: changeSource,
    tombstoneStore: tombstoneStore,
    codec: codec,
    batchApplier: ref.watch(batchApplierProvider),
    batchFactory: SyncBatchFactory(
      db: db,
      changeSource: changeSource,
      tombstoneStore: tombstoneStore,
      householdRepository: repo,
      clock: clock,
    ),
    appliedBundleLedger: ref.watch(appliedBundleLedgerProvider),
    diagnosticLog: ref.watch(syncDiagnosticLogProvider),
    settingsRepository: settingsRepo,
    cloudStoragePort: cloudStorage,
    clock: clock,
  );
});

final createHouseholdUseCaseProvider = Provider<CreateHouseholdUseCase>((ref) {
  final repo = ref.watch(householdRepositoryProvider);
  return CreateHouseholdUseCase(repository: repo);
});

final leaveHouseholdUseCaseProvider = Provider<LeaveHouseholdUseCase>((ref) {
  final repo = ref.watch(householdRepositoryProvider);
  return LeaveHouseholdUseCase(repo);
});

final setAreasUseCaseProvider = Provider<SetAreasUseCase>((ref) {
  final repo = ref.watch(householdRepositoryProvider);
  return SetAreasUseCase(repo);
});

final householdBackupPortProvider = Provider<HouseholdBackupPort?>(
  (ref) => null,
);

final joinHouseholdUseCaseProvider = Provider<JoinHouseholdUseCase>((ref) {
  final repo = ref.watch(householdRepositoryProvider);
  final backupPort = ref.watch(householdBackupPortProvider);
  return JoinHouseholdUseCase(repository: repo, backupPort: backupPort);
});

final lanPeerDiscoveryProvider = Provider<LanPeerDiscoveryPort>((ref) {
  return BonsoirLanPeerDiscovery();
});

final lanServerGuardProvider = Provider<LanServerGuard>((ref) {
  final limits = ref.watch(securityLimitsProvider);
  final clock = ref.watch(clockProvider);
  return LanServerGuard(limits: limits, clock: clock);
});

final syncBatchFactoryProvider = Provider<SyncBatchFactory>((ref) {
  final db = ref.watch(databaseProvider);
  final clock = ref.watch(clockProvider);
  final repo = ref.watch(householdRepositoryProvider);
  final registry = SyncTableRegistryImpl();

  return SyncBatchFactory(
    db: db,
    registry: registry,
    householdRepository: repo,
    clock: clock,
  );
});

final lanSyncTransportProvider = Provider<LanSyncTransport>((ref) {
  final db = ref.watch(databaseProvider);
  final clock = ref.watch(clockProvider);
  final repo = ref.watch(householdRepositoryProvider);
  final keyStore = ref.watch(householdKeyStoreProvider);
  final codec = ref.watch(syncBatchCodecProvider);
  final discovery = ref.watch(lanPeerDiscoveryProvider);
  final limits = ref.watch(securityLimitsProvider);
  final serverGuard = ref.watch(lanServerGuardProvider);
  final batchFactory = ref.watch(syncBatchFactoryProvider);
  final registry = SyncTableRegistryImpl();

  final transport = LanSyncTransport(
    householdRepository: repo,
    keyStore: keyStore,
    changeSource: DriftChangeSource(db: db, registry: registry),
    tombstoneStore: TombstoneStore(db: db, clock: clock),
    codec: codec,
    batchApplier: ref.watch(batchApplierProvider),
    batchFactory: batchFactory,
    memberAckStore: MemberAckStore(db: db, clock: clock),
    peerDiscovery: discovery,
    preferredPort: LanSyncTransport.defaultPort,
    clock: clock,
    db: db,
    limits: limits,
    serverGuard: serverGuard,
    diagnosticLog: ref.watch(syncDiagnosticLogProvider),
  );
  ref.onDispose(transport.stop);
  return transport;
});

final householdSyncCoordinatorProvider = Provider<HouseholdSyncCoordinator>((
  ref,
) {
  final db = ref.watch(databaseProvider);
  final clock = ref.watch(clockProvider);
  final repo = ref.watch(householdRepositoryProvider);
  final lanTransport = ref.watch(lanSyncTransportProvider);
  final compositeTransport = ref.watch(compositeSyncTransportProvider);
  final batchApplier = ref.watch(batchApplierProvider);
  final registry = SyncTableRegistryImpl();

  final coordinator = HouseholdSyncCoordinator.fromDatabase(
    householdStream: repo.watchHousehold(),
    lanTransport: lanTransport,
    phasedSyncRunner: (onPhase) =>
        compositeTransport.syncNow(onPhaseChanged: onPhase),
    database: db,
    onBatchApplied: batchApplier.onBatchApplied,
    tableRegistry: registry,
    clock: clock,
  );
  ref.onDispose(coordinator.dispose);
  return coordinator;
});

final compositeSyncTransportProvider = Provider<CompositeSyncTransport>((ref) {
  final lanTransport = ref.watch(lanSyncTransportProvider);
  final remoteTransport = ref.watch(remoteSyncTransportProvider);
  final settingsRepo = ref.watch(settingsRepositoryProvider);

  return CompositeSyncTransport(
    lanTransport: lanTransport,
    remoteTransport: remoteTransport,
    settingsRepository: settingsRepo,
  );
});

final syncNowUseCaseProvider = Provider<SyncNowUseCase>((ref) {
  final transport = ref.watch(compositeSyncTransportProvider);
  return SyncNowUseCase(transport);
});

final removeMemberUseCaseProvider = Provider<RemoveMemberUseCase>((ref) {
  final repo = ref.watch(householdRepositoryProvider);
  final keyStore = ref.watch(householdKeyStoreProvider);
  return RemoveMemberUseCase(repository: repo, keyStore: keyStore);
});

final pairingChannelProvider = Provider<PairingChannel>((ref) {
  final repo = ref.watch(householdRepositoryProvider);
  final keyStore = ref.watch(householdKeyStoreProvider);
  final clock = ref.watch(clockProvider);
  final idGen = ref.watch(idGeneratorProvider);
  return X25519PairingChannel(
    householdRepository: repo,
    keyStore: keyStore,
    clock: clock,
    idGenerator: idGen,
  );
});

final calendarOwnerGuardProvider = Provider<CalendarOwnerGuard>((ref) {
  final repo = ref.watch(householdRepositoryProvider);
  final db = ref.watch(databaseProvider);
  final clock = ref.watch(clockProvider);
  return CalendarOwnerGuard(householdRepository: repo, db: db, clock: clock);
});

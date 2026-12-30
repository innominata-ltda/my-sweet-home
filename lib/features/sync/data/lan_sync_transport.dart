library;

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:my_sweet_home/core/config/security_limits.dart';
import 'package:my_sweet_home/core/diagnostics/diagnostic_log_port.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/core/sync/domain/version_vector.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/sync/batch_applier.dart';
import 'package:my_sweet_home/data/sync/change_source.dart';
import 'package:my_sweet_home/data/sync/member_ack_store.dart';
import 'package:my_sweet_home/data/sync/sync_batch_factory.dart';
import 'package:my_sweet_home/data/sync/sync_table_registry_impl.dart';
import 'package:my_sweet_home/data/sync/tombstones.dart';
import 'package:my_sweet_home/features/sync/data/lan/discovery_tag.dart';
import 'package:my_sweet_home/features/sync/data/lan/frame_reader.dart';
import 'package:my_sweet_home/features/sync/data/lan/lan_auth_handshake.dart';
import 'package:my_sweet_home/features/sync/domain/lan_server_guard.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/models/household_sync_status.dart';
import 'package:my_sweet_home/features/sync/domain/ports/household_key_store.dart';
import 'package:my_sweet_home/features/sync/domain/ports/household_repository.dart';
import 'package:my_sweet_home/features/sync/domain/ports/lan_peer_discovery_port.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_batch_codec.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';

/// Implementation of local network (Wi-Fi / LAN) synchronization transport
/// via sockets TCP e pacotes cifrados com AES-256-GCM (RF-122, CA-3.1, CA-3.2, CA-6.2, T-11).
class LanSyncTransport implements SyncTransportPort {
  static const int defaultPort = 42424;

  final HouseholdRepository householdRepository;
  final HouseholdKeyStore keyStore;
  final ChangeSource changeSource;
  final TombstoneStore tombstoneStore;
  final SyncBatchCodec codec;
  final BatchApplier batchApplier;
  final SyncBatchFactory? batchFactory;
  final MemberAckStore? memberAckStore;
  final LanPeerDiscoveryPort? peerDiscovery;
  final int preferredPort;
  final Clock clock;
  final AppDatabase? db;
  final SecurityLimits limits;
  final LanServerGuard? serverGuard;
  final Uint8List Function(int)? randomBytes;
  final DiagnosticLogPort? diagnosticLog;

  ServerSocket? _serverSocket;
  StreamSubscription<List<LanCandidate>>? _discoverySub;
  String? _activeHouseholdId;
  String? _activeTag;
  Future<Result<void, Failure>>? _inFlightStart;
  final Map<String, LanCandidate> _candidates = {};
  final List<DiscoveredPeer> _peers = [];
  final _peersController = StreamController<List<DiscoveredPeer>>.broadcast();

  LanSyncTransport({
    required this.householdRepository,
    required this.keyStore,
    required this.changeSource,
    required this.tombstoneStore,
    required this.codec,
    required this.batchApplier,
    this.batchFactory,
    this.memberAckStore,
    this.peerDiscovery,
    this.preferredPort = 0,
    this.clock = const SystemClock(),
    this.db,
    this.limits = const SecurityLimits(),
    this.serverGuard,
    this.randomBytes,
    this.diagnosticLog,
  });

  final SyncTableRegistry _registry = SyncTableRegistryImpl();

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

  /// Open TCP port of server (useful for loopback tests with ephemeral port).
  int? get serverPort => _serverSocket?.port;

  /// Manually adds discovered peer (useful for loopback tests and IP fallback, RF-122).
  void registerPeer(DiscoveredPeer peer) {
    _peers.removeWhere(
      (p) =>
          p.siteId == peer.siteId ||
          (p.address == peer.address && p.port == peer.port),
    );
    _peers.add(peer);
    _peersController.add(List.unmodifiable(_peers));
    if (db != null && !peer.address.startsWith('127.')) {
      unawaited(
        db!.customStatement(
          '''
          INSERT OR REPLACE INTO settings (key, value)
          VALUES (?, ?);
          ''',
          ['sync_peer_${peer.siteId}_ip', '${peer.address}:${peer.port}'],
        ),
      );
    }
    unawaited(
      householdRepository.upsertMember(
        siteId: peer.siteId,
        deviceName: (peer.name != null && peer.name!.isNotEmpty)
            ? peer.name!
            : 'Aparelho Descoberto',
        lastSeenAt: clock.nowUtc(),
      ),
    );
  }

  List<DiscoveredPeer> get peers => List.unmodifiable(_peers);

  /// Limpa a lista de pares.
  void clearPeers() {
    _peers.clear();
    _peersController.add(const []);
  }

  int? get listeningPort => _serverSocket?.port;

  @override
  Future<Result<void, Failure>> start() {
    final inFlight = _inFlightStart;
    if (inFlight != null) return inFlight;
    final future = _doStart().whenComplete(() {
      _inFlightStart = null;
    });
    _inFlightStart = future;
    return future;
  }

  Future<Result<void, Failure>> _doStart() async {
    try {
      if (_serverSocket == null) {
        final portToBind = preferredPort > 0 ? preferredPort : defaultPort;
        try {
          _serverSocket = await ServerSocket.bind(
            InternetAddress.anyIPv4,
            portToBind,
          );
        } catch (_) {
          _serverSocket = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
        }
        _serverSocket!.listen(
          _handleIncomingConnection,
          onError: (e) {
            // Network errors logged silently without crashing the app (CA-6.2)
          },
        );
      }

      if (peerDiscovery != null) {
        final householdRes = await householdRepository.getHousehold();
        final household = householdRes.valueOrNull;
        final keyRes = await keyStore.read();
        final key = keyRes.valueOrNull;
        if (household != null && key != null && _serverSocket != null) {
          final discoveryTag = DiscoveryTag(key);
          final todayTag = await discoveryTag.tagFor(clock.nowUtc());

          if (_activeHouseholdId == household.id &&
              _activeTag == todayTag &&
              _discoverySub != null) {
            return const Ok(null);
          }

          await _discoverySub?.cancel();
          _discoverySub = peerDiscovery!.watchCandidates().listen((candidates) {
            unawaited(_onCandidatesDiscovered(candidates, household, key));
          });

          await peerDiscovery!.start(
            port: _serverSocket!.port,
            advertisedTag: todayTag,
          );
          _activeHouseholdId = household.id;
          _activeTag = todayTag;
        }
      }

      return const Ok(null);
    } catch (e) {
      return Err(
        StorageFailure(detail: 'Falha ao iniciar servidor LAN: $e', cause: e),
      );
    }
  }

  @override
  Future<Result<void, Failure>> stop() async {
    try {
      _activeHouseholdId = null;
      _activeTag = null;
      await _discoverySub?.cancel();
      _discoverySub = null;
      _candidates.clear();
      await peerDiscovery?.stop();

      await _serverSocket?.close();
      _serverSocket = null;
      return const Ok(null);
    } catch (e) {
      return Err(
        StorageFailure(detail: 'Falha ao parar servidor LAN: $e', cause: e),
      );
    }
  }

  Future<void> _onCandidatesDiscovered(
    List<LanCandidate> candidates,
    Household household,
    HouseholdKey key,
  ) async {
    final acceptedTags = await DiscoveryTag(key).acceptedAt(clock.nowUtc());
    _candidates.clear();
    for (final candidate in candidates) {
      if (acceptedTags.contains(candidate.tag)) {
        if (candidate.address == '127.0.0.1' &&
            candidate.port == _serverSocket?.port) {
          continue;
        }
        _candidates['${candidate.address}:${candidate.port}'] = candidate;
      }
    }

    // Tenta autenticar e registrar novos candidatos anunciados (CA-2.10)
    for (final candidate in _candidates.values.toList()) {
      final alreadyRegistered = _peers.any(
        (p) => p.address == candidate.address && p.port == candidate.port,
      );
      if (!alreadyRegistered) {
        unawaited(_authenticateAndRegisterCandidate(candidate, household, key));
      }
    }
  }

  Future<String?> _resolveLocalMemberName(Household household) async {
    final membersRes = await householdRepository.getMembers();
    final members = membersRes.valueOrNull ?? [];
    for (final m in members) {
      if (m.siteId == household.localSiteId && m.name.isNotEmpty) {
        return m.name;
      }
    }
    return null;
  }

  Future<String> _resolveLocalDeviceName(Household household) async {
    return await _resolveLocalMemberName(household) ?? household.name;
  }

  Future<void> _authenticateAndRegisterCandidate(
    LanCandidate candidate,
    Household household,
    HouseholdKey key,
  ) async {
    Socket? socket;
    FrameReader? reader;
    try {
      final localDeviceName = await _resolveLocalDeviceName(household);
      socket = await Socket.connect(
        candidate.address,
        candidate.port,
        timeout: limits.lanPreAuthTimeout,
      );
      reader = FrameReader(socket);
      final handshake = LanAuthHandshake(
        key: key,
        randomBytes: _getRandomBytes,
      );
      final authRes = await handshake.runAsClient(
        reader,
        socket,
        limits,
        localSiteId: household.localSiteId,
        localDeviceName: localDeviceName,
      );
      if (authRes.isOk) {
        final session = authRes.valueOrNull!;
        final remoteSiteId = session.remoteSiteId;
        final remoteName = session.remoteDeviceName;
        if (remoteSiteId != null && remoteSiteId.isNotEmpty) {
          final peer = DiscoveredPeer(
            siteId: remoteSiteId,
            name: (remoteName != null && remoteName.isNotEmpty)
                ? remoteName
                : 'Aparelho Descoberto',
            address: candidate.address,
            port: candidate.port,
          );
          registerPeer(peer);
        }
      }
    } catch (_) {
      // Ignore temporary connection failures
    } finally {
      await reader?.cancel();
      socket?.destroy();
    }
  }

  @override
  Stream<List<DiscoveredPeer>> watchPeers() async* {
    yield List.unmodifiable(_peers);
    yield* _peersController.stream;
  }

  Future<void> _writeMessage(Socket socket, Uint8List data) async {
    final header = ByteData(4)..setUint32(0, data.length);
    socket.add(header.buffer.asUint8List());
    socket.add(data);
    await socket.flush();
  }

  String? _findPeerDeviceName(String siteId) {
    try {
      final match = _peers.firstWhere((p) => p.siteId == siteId);
      if (match.name != null && match.name!.isNotEmpty) return match.name;
    } catch (_) {}
    return null;
  }

  Uint8List _getRandomBytes(int count) {
    if (randomBytes != null) return randomBytes!(count);
    final rand = Random.secure();
    return Uint8List.fromList(List.generate(count, (_) => rand.nextInt(256)));
  }

  /// Handles inbound connection from another device on LAN (bidirectional).
  Future<void> _handleIncomingConnection(Socket socket) async {
    final remoteIp = socket.remoteAddress.address;
    final guard = serverGuard;
    if (guard != null && !guard.tryAcquire(remoteIp)) {
      socket.destroy();
      return;
    }

    final reader = FrameReader(socket);
    try {
      final householdRes = await householdRepository.getHousehold();
      final household = householdRes.valueOrNull;
      final keyRes = await keyStore.read();
      final key = keyRes.valueOrNull;

      if (household == null || key == null) {
        socket.destroy();
        return;
      }

      // Mutual authentication via challenge-response (RN-403, RN-404, CA-2.1)
      final localMemberName = await _resolveLocalMemberName(household);
      final localDeviceName = localMemberName ?? household.name;
      final handshake = LanAuthHandshake(
        key: key,
        randomBytes: _getRandomBytes,
      );

      final authResult = await handshake.runAsServer(
        reader,
        socket,
        limits,
        localSiteId: household.localSiteId,
        localDeviceName: localDeviceName,
      );
      if (authResult.isErr) {
        guard?.recordAuthFailure(remoteIp);
        socket.destroy();
        return;
      }
      await socket.flush();

      final session = authResult.valueOrNull!;

      // Check whether peer is announced candidate or already paired member (RN-410, CA-2.8, CA-2.10)
      final membersRes = await householdRepository.getMembers();
      final members = membersRes.valueOrNull ?? [];
      final handshakeSiteId = session.remoteSiteId;
      final isHandshakePaired =
          handshakeSiteId != null &&
          handshakeSiteId.isNotEmpty &&
          members.any((m) => m.siteId == handshakeSiteId);
      final announcedCandidate = _candidates.values
          .cast<LanCandidate?>()
          .firstWhere((c) => c?.address == remoteIp, orElse: () => null);
      final isAnnounced = announcedCandidate != null;

      if ((isAnnounced || isHandshakePaired) &&
          handshakeSiteId != null &&
          handshakeSiteId.isNotEmpty) {
        final regAddress =
            announcedCandidate?.address ?? socket.remoteAddress.address;
        final regPort =
            announcedCandidate?.port ??
            (preferredPort > 0 ? preferredPort : defaultPort);
        final peerName =
            (session.remoteDeviceName != null &&
                session.remoteDeviceName!.isNotEmpty)
            ? session.remoteDeviceName!
            : (_findPeerDeviceName(handshakeSiteId) ?? 'Aparelho Conectado');

        registerPeer(
          DiscoveredPeer(
            siteId: handshakeSiteId,
            name: peerName,
            address: regAddress,
            port: regPort,
          ),
        );
        await householdRepository.upsertMember(
          siteId: handshakeSiteId,
          deviceName: peerName,
          lastSeenAt: clock.nowUtc(),
        );
      }

      // Read post-authentication binary packet (RN-405, CA-2.2)
      final payload = await reader.next(
        maxBytes: limits.lanMaxMessageBytes,
        timeout: limits.lanReadTimeout,
      );

      if (payload != null && payload.isNotEmpty) {
        final openResult = await codec.open(payload, session.sessionKey);
        if (openResult.isOk) {
          final batch = openResult.valueOrNull!;
          if (batch.householdId == household.id) {
            await batchApplier.apply(batch);

            final effectiveSiteId =
                (session.remoteSiteId != null &&
                    session.remoteSiteId!.isNotEmpty)
                ? session.remoteSiteId!
                : batch.fromSiteId;

            final isPaired = members.any((m) => m.siteId == effectiveSiteId);

            if (isAnnounced || isPaired) {
              final regAddress =
                  announcedCandidate?.address ?? socket.remoteAddress.address;
              final regPort =
                  announcedCandidate?.port ??
                  (preferredPort > 0 ? preferredPort : defaultPort);
              final peerName =
                  (session.remoteDeviceName != null &&
                      session.remoteDeviceName!.isNotEmpty)
                  ? session.remoteDeviceName!
                  : (_findPeerDeviceName(effectiveSiteId) ??
                        'Aparelho Conectado');

              registerPeer(
                DiscoveredPeer(
                  siteId: effectiveSiteId,
                  name: peerName,
                  address: regAddress,
                  port: regPort,
                ),
              );
              await householdRepository.upsertMember(
                siteId: effectiveSiteId,
                deviceName: peerName,
                lastSeenAt: clock.nowUtc(),
              );
            }

            // Reply back with local changes of this device (two-way sync)
            try {
              final SyncBatch responseBatch;
              if (batchFactory != null) {
                final factoryRes = await batchFactory!.forRecipient(
                  batch.senderVector,
                );
                responseBatch =
                    factoryRes.valueOrNull ??
                    SyncBatch(
                      householdId: household.id,
                      fromSiteId: household.localSiteId,
                      fromDeviceName: localMemberName,
                      senderVector: await changeSource.localVector(),
                      changes:
                          (await changeSource.changesNotCoveredBy(
                            batch.senderVector,
                            household.sharedAreas,
                          )).valueOrNull ??
                          [],
                      purged: await _sharedTombstones(
                        household,
                        batch.senderVector,
                      ),
                    );
              } else {
                final localChangesRes = await changeSource.changesNotCoveredBy(
                  batch.senderVector,
                  household.sharedAreas,
                );
                final localChanges = localChangesRes.valueOrNull ?? [];
                final tombstones = await _sharedTombstones(
                  household,
                  batch.senderVector,
                );
                final localVector = await changeSource.localVector();

                responseBatch = SyncBatch(
                  householdId: household.id,
                  fromSiteId: household.localSiteId,
                  fromDeviceName: localMemberName,
                  senderVector: localVector,
                  changes: localChanges,
                  purged: tombstones,
                );
              }

              final sealRes = await codec.seal(
                responseBatch,
                session.sessionKey,
              );
              if (sealRes.isOk) {
                final responseBytes = sealRes.valueOrNull!;
                await _writeMessage(socket, responseBytes);
              }
            } catch (e, stack) {
              unawaited(_recordDiagnostic('sync.lan.response', e, stack));
            }
          }
        }
      }
    } catch (e, stack) {
      unawaited(_recordDiagnostic('sync.lan.server', e, stack));
    } finally {
      guard?.release();
      await reader.cancel();
      socket.destroy();
    }
  }

  @override
  Future<Result<SyncReport, Failure>> syncNow({
    SyncPhaseCallback? onPhaseChanged,
  }) async {
    try {
      final householdRes = await householdRepository.getHousehold();
      final household = householdRes.valueOrNull;
      if (household == null) {
        return const Ok(SyncReport());
      }

      final keyRes = await keyStore.read();
      final key = keyRes.valueOrNull;
      if (key == null) {
        return const Err(HouseholdFailure('Chave da casa ausente.'));
      }

      final emitPhase = monotonicPhaseCallback(onPhaseChanged);
      emitPhase?.call(HouseholdSyncPhase.connecting);

      // Attempt to recover saved known IPs if in-memory list is empty
      if (_peers.isEmpty && db != null) {
        try {
          final cachedIps = await db!
              .customSelect(
                "SELECT key, value FROM settings WHERE key LIKE 'sync_peer_%_ip';",
              )
              .get();
          for (final row in cachedIps) {
            final keyStr = row.read<String>('key');
            final val = row.read<String>('value');
            final parts = val.split(':');
            if (parts.isNotEmpty && parts[0].isNotEmpty) {
              const prefix = 'sync_peer_';
              const suffix = '_ip';
              final siteId =
                  (keyStr.startsWith(prefix) &&
                      keyStr.endsWith(suffix) &&
                      keyStr.length > prefix.length + suffix.length)
                  ? keyStr.substring(
                      prefix.length,
                      keyStr.length - suffix.length,
                    )
                  : 'cached_peer';
              final addr = parts[0];
              final port = parts.length > 1
                  ? int.tryParse(parts[1]) ??
                        (preferredPort > 0 ? preferredPort : defaultPort)
                  : (preferredPort > 0 ? preferredPort : defaultPort);
              registerPeer(
                DiscoveredPeer(
                  siteId: siteId,
                  name: 'Aparelho Conhecido',
                  address: addr,
                  port: port,
                ),
              );
            }
          }
        } catch (_) {}
      }

      // If still empty but valid announced candidates exist, include for contact (RN-410)
      if (_peers.isEmpty && _candidates.isNotEmpty) {
        for (final candidate in _candidates.values) {
          _peers.add(
            DiscoveredPeer(
              siteId: 'candidate_${candidate.address}_${candidate.port}',
              name: 'Aparelho Anunciado',
              address: candidate.address,
              port: candidate.port,
            ),
          );
        }
      }

      if (_peers.isEmpty) {
        return const Ok(SyncReport());
      }

      final localMemberName = await _resolveLocalMemberName(household);
      final localDeviceName = localMemberName ?? household.name;
      Map<String, VersionVector>? memberAcks;
      final ackStore =
          memberAckStore ??
          (db != null ? MemberAckStore(db: db!, clock: clock) : null);
      if (batchFactory != null && ackStore != null) {
        try {
          memberAcks = await ackStore.activeMemberAcks(household.id);
        } catch (_) {}
      }

      final outcomes = await Future.wait(
        List<DiscoveredPeer>.from(_peers).map(
          (peer) => _syncWithPeer(
            peer: peer,
            household: household,
            key: key,
            localDeviceName: localDeviceName,
            localMemberName: localMemberName,
            memberAcks: memberAcks,
            onPhaseChanged: emitPhase,
          ),
        ),
      );

      var sentCount = 0;
      var appliedCount = 0;
      var contacted = 0;
      var sentByTable = const <String, int>{};
      var appliedByTable = const <String, int>{};
      Failure? firstFailure;
      for (final outcome in outcomes) {
        sentCount += outcome.sent;
        appliedCount += outcome.applied;
        contacted += outcome.contacted;
        sentByTable = mergeTableCounts(sentByTable, outcome.sentByTable);
        appliedByTable = mergeTableCounts(
          appliedByTable,
          outcome.appliedByTable,
        );
        firstFailure ??= outcome.failure;
      }

      if (firstFailure != null) {
        return Err(firstFailure);
      }

      return Ok(
        SyncReport(
          sentChangesCount: sentCount,
          appliedChangesCount: appliedCount,
          peersContactedCount: contacted,
          sentByTable: sentByTable,
          appliedByTable: appliedByTable,
        ),
      );
    } catch (e, stack) {
      await _recordDiagnostic(
        'sync.lan.sync',
        e,
        stack,
        level: DiagnosticLevel.error,
      );
      return const Err(NetworkFailure(isOffline: false));
    }
  }

  Future<_PeerSyncOutcome> _syncWithPeer({
    required DiscoveredPeer peer,
    required Household household,
    required HouseholdKey key,
    required String localDeviceName,
    required String? localMemberName,
    required Map<String, VersionVector>? memberAcks,
    SyncPhaseCallback? onPhaseChanged,
  }) async {
    var sentCount = 0;
    var appliedCount = 0;
    var sentByTable = const <String, int>{};
    var appliedByTable = const <String, int>{};
    Socket? clientSocket;
    FrameReader? reader;
    try {
      clientSocket = await Socket.connect(
        peer.address,
        peer.port,
        timeout: limits.lanPreAuthTimeout,
      );
      reader = FrameReader(clientSocket);

      // Mutual authentication via challenge-response (RN-403, RN-404, CA-2.1)
      final handshake = LanAuthHandshake(
        key: key,
        randomBytes: _getRandomBytes,
      );
      final authResult = await handshake.runAsClient(
        reader,
        clientSocket,
        limits,
        localSiteId: household.localSiteId,
        localDeviceName: localDeviceName,
      );
      if (authResult.isErr) {
        await _recordDiagnostic(
          'sync.lan.handshake',
          authResult.failureOrNull!,
          StackTrace.current,
        );
        return const _PeerSyncOutcome();
      }

      final session = authResult.valueOrNull!;
      final authSiteId =
          (session.remoteSiteId != null && session.remoteSiteId!.isNotEmpty)
          ? session.remoteSiteId!
          : peer.siteId;

      final batch = await _buildOutboundBatch(
        household: household,
        peerVector: memberAcks?[authSiteId],
        localMemberName: localMemberName,
      );
      final sealRes = await codec.seal(batch, session.sessionKey);
      Failure? peerFailure;
      if (sealRes.isOk) {
        onPhaseChanged?.call(HouseholdSyncPhase.sending);
        await _writeMessage(clientSocket, sealRes.valueOrNull!);
        sentCount = batch.changes.length + batch.purged.length;
        sentByTable = countBatchByTable(batch);
        onPhaseChanged?.call(HouseholdSyncPhase.receiving);
        final received = await _readAndApplyResponse(
          reader: reader,
          session: session,
          household: household,
          peer: peer,
        );
        appliedCount = received.applied;
        appliedByTable = received.appliedByTable;
        peerFailure = received.failure;
      }

      final effectivePeerName =
          (session.remoteDeviceName != null &&
              session.remoteDeviceName!.isNotEmpty)
          ? session.remoteDeviceName!
          : ((peer.name != null && peer.name!.isNotEmpty)
                ? peer.name!
                : 'Aparelho Conectado');
      await householdRepository.upsertMember(
        siteId: authSiteId,
        deviceName: effectivePeerName,
        lastSeenAt: clock.nowUtc(),
      );
      return _PeerSyncOutcome(
        sent: sentCount,
        applied: appliedCount,
        contacted: 1,
        sentByTable: sentByTable,
        appliedByTable: appliedByTable,
        failure: peerFailure,
      );
    } catch (e, stack) {
      await _recordDiagnostic('sync.lan.peer', e, stack);
      return const _PeerSyncOutcome();
    } finally {
      await reader?.cancel();
      clientSocket?.destroy();
    }
  }

  Future<({int applied, Map<String, int> appliedByTable, Failure? failure})>
  _readAndApplyResponse({
    required FrameReader reader,
    required LanSession session,
    required Household household,
    required DiscoveredPeer peer,
  }) async {
    const empty = (applied: 0, appliedByTable: <String, int>{}, failure: null);
    try {
      final responseBytes = await reader.next(
        maxBytes: limits.lanMaxMessageBytes,
        timeout: limits.lanReadTimeout,
      );
      if (responseBytes == null || responseBytes.isEmpty) return empty;
      final openRes = await codec.open(responseBytes, session.sessionKey);
      if (!openRes.isOk) {
        final failure = openRes.failureOrNull!;
        await _recordDiagnostic('sync.lan.open', failure, StackTrace.current);
        return (
          applied: 0,
          appliedByTable: const <String, int>{},
          failure: failure,
        );
      }
      final responseBatch = openRes.valueOrNull!;
      if (responseBatch.householdId != household.id) return empty;

      var applied = 0;
      var appliedByTable = const <String, int>{};
      Failure? applyFailure;
      final applyRes = await batchApplier.apply(responseBatch);
      final report = applyRes.valueOrNull;
      if (applyRes.isOk && report != null) {
        applied = report.appliedChangesCount + report.appliedTombstonesCount;
        if (applied > 0) {
          appliedByTable = countBatchByTable(responseBatch);
        }
      } else if (applyRes.isErr) {
        applyFailure = applyRes.failureOrNull!;
        await _recordDiagnostic(
          'sync.lan.apply',
          applyFailure,
          StackTrace.current,
        );
      }
      final peerName =
          (session.remoteDeviceName != null &&
              session.remoteDeviceName!.isNotEmpty)
          ? session.remoteDeviceName!
          : ((peer.name != null && peer.name!.isNotEmpty)
                ? peer.name!
                : 'Aparelho Conectado');
      final effectiveSiteId =
          (session.remoteSiteId != null && session.remoteSiteId!.isNotEmpty)
          ? session.remoteSiteId!
          : responseBatch.fromSiteId;
      registerPeer(
        DiscoveredPeer(
          siteId: effectiveSiteId,
          name: peerName,
          address: peer.address,
          port: peer.port,
        ),
      );
      await householdRepository.upsertMember(
        siteId: effectiveSiteId,
        deviceName: peerName,
        lastSeenAt: clock.nowUtc(),
      );
      return (
        applied: applied,
        appliedByTable: appliedByTable,
        failure: applyFailure,
      );
    } catch (e, stack) {
      await _recordDiagnostic('sync.lan.response', e, stack);
      return (
        applied: 0,
        appliedByTable: const <String, int>{},
        failure: StorageFailure(detail: 'LAN response failed: $e', cause: e),
      );
    }
  }

  Future<SyncBatch> _buildOutboundBatch({
    required Household household,
    required VersionVector? peerVector,
    String? localMemberName,
  }) async {
    if (batchFactory != null) {
      final factoryRes = await batchFactory!.forRecipient(peerVector);
      if (factoryRes.isOk && factoryRes.valueOrNull != null) {
        return factoryRes.valueOrNull!;
      }
    }
    final effectivePeerVector = peerVector ?? VersionVector.empty;
    final changesRes = await changeSource.changesNotCoveredBy(
      effectivePeerVector,
      household.sharedAreas,
    );
    return SyncBatch(
      householdId: household.id,
      fromSiteId: household.localSiteId,
      fromDeviceName: localMemberName,
      senderVector: await changeSource.localVector(),
      changes: changesRes.valueOrNull ?? [],
      purged: await _sharedTombstones(household, effectivePeerVector),
    );
  }

  void dispose() {
    stop();
    _peersController.close();
  }
}

final class _PeerSyncOutcome {
  final int sent;
  final int applied;
  final int contacted;
  final Map<String, int> sentByTable;
  final Map<String, int> appliedByTable;
  final Failure? failure;

  const _PeerSyncOutcome({
    this.sent = 0,
    this.applied = 0,
    this.contacted = 0,
    this.sentByTable = const {},
    this.appliedByTable = const {},
    this.failure,
  });
}

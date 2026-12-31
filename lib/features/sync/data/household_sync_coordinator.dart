library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/sync/domain/sync_applied_event.dart';
import 'package:my_sweet_home/core/sync/domain/sync_table_registry.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/sync/sync_table_registry_impl.dart';
import 'package:my_sweet_home/features/sync/domain/models/household.dart';
import 'package:my_sweet_home/features/sync/domain/models/household_sync_status.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';

export 'package:my_sweet_home/features/sync/domain/models/household_sync_status.dart';

/// Coordinates household LAN transport lifecycle and automatic debounced,
/// coalesced background synchronization.
class HouseholdSyncCoordinator {
  static const Duration defaultDebounceDuration = Duration(seconds: 2);
  static const Duration defaultEchoSuppressionWindow = Duration(
    milliseconds: 500,
  );
  static const Duration defaultInitialBackoff = Duration(seconds: 5);
  static const Duration defaultMaxBackoff = Duration(minutes: 2);

  final Stream<Household?> _householdStream;
  final SyncTransportPort _lanTransport;
  final Future<Result<SyncReport, Failure>> Function()? _syncRunner;
  final Future<Result<SyncReport, Failure>> Function(
    SyncPhaseCallback onPhaseChanged,
  )?
  _phasedSyncRunner;
  final Stream<Set<String>> _tableUpdates;
  final Stream<SyncAppliedEvent> _onBatchApplied;
  final SyncTableRegistry _tableRegistry;
  final Clock _clock;
  final Duration _debounceDuration;
  final Duration _echoSuppressionWindow;
  final Duration _initialBackoff;
  final Duration _maxBackoff;
  final bool _skipInitialTableUpdates;

  final ValueNotifier<HouseholdSyncStatus> _statusNotifier = ValueNotifier(
    const HouseholdSyncStatus(),
  );
  final StreamController<HouseholdSyncStatus> _statusController =
      StreamController<HouseholdSyncStatus>.broadcast();

  StreamSubscription<Household?>? _householdSub;
  StreamSubscription<Set<String>>? _tableUpdatesSub;
  StreamSubscription<SyncAppliedEvent>? _batchAppliedSub;
  StreamSubscription<List<DiscoveredPeer>>? _peersSub;
  Timer? _debounceTimer;
  Timer? _backoffTimer;
  Future<Result<SyncReport, Failure>>? _inFlightSync;

  bool _started = false;
  bool _disposed = false;
  bool _hasActiveHousehold = false;
  bool _resyncRequested = false;
  bool _pendingTriggerWasTableUpdate = false;
  bool _knownPeerIdsInitialized = false;
  final Set<String> _knownPeerIds = <String>{};
  DateTime? _suppressTableUpdatesUntil;
  int _consecutiveFailures = 0;

  HouseholdSyncCoordinator({
    required Stream<Household?> householdStream,
    required SyncTransportPort lanTransport,
    Future<Result<SyncReport, Failure>> Function()? syncRunner,
    Future<Result<SyncReport, Failure>> Function(
      SyncPhaseCallback onPhaseChanged,
    )?
    phasedSyncRunner,
    required Stream<Set<String>> tableUpdates,
    required Stream<SyncAppliedEvent> onBatchApplied,
    SyncTableRegistry? tableRegistry,
    Clock clock = const SystemClock(),
    Duration debounceDuration = defaultDebounceDuration,
    Duration echoSuppressionWindow = defaultEchoSuppressionWindow,
    Duration initialBackoff = defaultInitialBackoff,
    Duration maxBackoff = defaultMaxBackoff,
    bool skipInitialTableUpdates = false,
  }) : assert(syncRunner != null || phasedSyncRunner != null),
       _householdStream = householdStream,
       _lanTransport = lanTransport,
       _syncRunner = syncRunner,
       _phasedSyncRunner = phasedSyncRunner,
       _tableUpdates = tableUpdates,
       _onBatchApplied = onBatchApplied,
       _tableRegistry = tableRegistry ?? SyncTableRegistryImpl(),
       _clock = clock,
       _debounceDuration = debounceDuration,
       _echoSuppressionWindow = echoSuppressionWindow,
       _initialBackoff = initialBackoff,
       _maxBackoff = maxBackoff,
       _skipInitialTableUpdates = skipInitialTableUpdates;

  factory HouseholdSyncCoordinator.fromDatabase({
    required Stream<Household?> householdStream,
    required SyncTransportPort lanTransport,
    Future<Result<SyncReport, Failure>> Function()? syncRunner,
    Future<Result<SyncReport, Failure>> Function(
      SyncPhaseCallback onPhaseChanged,
    )?
    phasedSyncRunner,
    required AppDatabase database,
    required Stream<SyncAppliedEvent> onBatchApplied,
    SyncTableRegistry? tableRegistry,
    Clock clock = const SystemClock(),
    Duration debounceDuration = defaultDebounceDuration,
  }) => HouseholdSyncCoordinator(
    householdStream: householdStream,
    lanTransport: lanTransport,
    syncRunner: syncRunner,
    phasedSyncRunner: phasedSyncRunner,
    tableUpdates: database.tableUpdates().map(
      (updates) => updates.map((u) => u.table).toSet(),
    ),
    onBatchApplied: onBatchApplied,
    tableRegistry: tableRegistry,
    clock: clock,
    debounceDuration: debounceDuration,
  );

  ValueListenable<HouseholdSyncStatus> get status => _statusNotifier;
  Stream<HouseholdSyncStatus> get statusStream => _statusController.stream;
  HouseholdSyncStatus get currentStatus => _statusNotifier.value;

  void start() {
    if (_disposed || _started) return;
    _started = true;
    _householdSub = _householdStream.listen(
      _onHouseholdChanged,
      onError: (_, _) {},
      cancelOnError: false,
    );
    final updates = _skipInitialTableUpdates
        ? _tableUpdates.skip(1)
        : _tableUpdates;
    _tableUpdatesSub = updates.listen(
      _onTablesUpdated,
      onError: (_, _) {},
      cancelOnError: false,
    );
    _batchAppliedSub = _onBatchApplied.listen(
      _onRemoteBatchApplied,
      onError: (_, _) {},
      cancelOnError: false,
    );
    _peersSub = _lanTransport.watchPeers().listen(
      _onPeersChanged,
      onError: (_, _) {},
      cancelOnError: false,
    );
  }

  void onAppResumed() {
    if (_disposed || !_hasActiveHousehold) return;
    unawaited(syncNow());
  }

  Future<Result<SyncReport, Failure>> syncNow() {
    if (_disposed) return Future.value(const Ok(SyncReport()));
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _pendingTriggerWasTableUpdate = false;
    _backoffTimer?.cancel();
    _backoffTimer = null;
    final inFlight = _inFlightSync;
    if (inFlight != null) {
      _resyncRequested = true;
      return inFlight;
    }
    final future = _runSyncLoop().whenComplete(() => _inFlightSync = null);
    _inFlightSync = future;
    return future;
  }

  void _onHouseholdChanged(Household? household) {
    if (_disposed) return;
    final wasActive = _hasActiveHousehold;
    _hasActiveHousehold = household != null;
    if (household != null && !wasActive) {
      unawaited(_lanTransport.start());
    } else if (household == null) {
      _debounceTimer?.cancel();
      _debounceTimer = null;
      _backoffTimer?.cancel();
      _backoffTimer = null;
      _resyncRequested = false;
      _pendingTriggerWasTableUpdate = false;
      _knownPeerIdsInitialized = false;
      _knownPeerIds.clear();
      _consecutiveFailures = 0;
      if (wasActive) unawaited(_lanTransport.stop());
    }
  }

  void _onTablesUpdated(Set<String> tables) {
    if (_disposed || !_hasActiveHousehold || tables.isEmpty) return;
    final suppressUntil = _suppressTableUpdatesUntil;
    if (suppressUntil != null && _clock.nowUtc().isBefore(suppressUntil)) {
      return;
    }
    if (!tables.any(_isSharedTable)) return;
    _scheduleDebouncedSync(fromTableUpdate: true);
  }

  bool _isSharedTable(String table) {
    if (_tableRegistry.isLocal(table)) return false;
    final spec = _tableRegistry.findTable(table);
    return spec != null && !spec.derived;
  }

  void _onRemoteBatchApplied(SyncAppliedEvent event) {
    if (_disposed) return;
    _suppressTableUpdatesUntil = _clock.nowUtc().add(_echoSuppressionWindow);
    if (_pendingTriggerWasTableUpdate && _debounceTimer != null) {
      _debounceTimer?.cancel();
      _debounceTimer = null;
      _pendingTriggerWasTableUpdate = false;
    }
  }

  void _onPeersChanged(List<DiscoveredPeer> peers) {
    if (_disposed) return;
    if (!_knownPeerIdsInitialized) {
      _knownPeerIdsInitialized = true;
      _knownPeerIds.addAll(peers.map((p) => p.siteId));
      return;
    }
    var hasNewPeer = false;
    for (final peer in peers) {
      if (_knownPeerIds.add(peer.siteId)) hasNewPeer = true;
    }
    if (hasNewPeer && _hasActiveHousehold) {
      _scheduleDebouncedSync(fromTableUpdate: false);
    }
  }

  void _scheduleDebouncedSync({required bool fromTableUpdate}) {
    if (_disposed || !_hasActiveHousehold) return;
    if (_inFlightSync != null) {
      _resyncRequested = true;
      return;
    }
    _debounceTimer?.cancel();
    _pendingTriggerWasTableUpdate = fromTableUpdate;
    _debounceTimer = Timer(_debounceDuration, () {
      _debounceTimer = null;
      _pendingTriggerWasTableUpdate = false;
      if (!_disposed && _hasActiveHousehold) unawaited(syncNow());
    });
  }

  Future<Result<SyncReport, Failure>> _runSyncLoop() async {
    Result<SyncReport, Failure> lastResult = const Ok(SyncReport());
    do {
      _resyncRequested = false;
      if (_disposed || !_hasActiveHousehold) return const Ok(SyncReport());
      _updateStatus(
        _statusNotifier.value.copyWith(
          state: HouseholdSyncState.syncing,
          phase: HouseholdSyncPhase.connecting,
        ),
      );
      var running = true;
      void onPhase(HouseholdSyncPhase phase) {
        if (!running || _disposed) return;
        if (phase == HouseholdSyncPhase.idle ||
            phase == HouseholdSyncPhase.synced ||
            phase == HouseholdSyncPhase.error) {
          return;
        }
        _updateStatus(
          _statusNotifier.value.copyWith(
            state: HouseholdSyncState.syncing,
            phase: phase,
          ),
        );
      }

      try {
        lastResult = _phasedSyncRunner != null
            ? await _phasedSyncRunner(onPhase)
            : await _syncRunner!();
      } catch (_) {
        lastResult = const Err(NetworkFailure(isOffline: false));
      } finally {
        running = false;
      }
      if (_disposed) return lastResult;
      if (lastResult.isOk) {
        _consecutiveFailures = 0;
        _updateStatus(
          HouseholdSyncStatus(
            state: HouseholdSyncState.idle,
            phase: HouseholdSyncPhase.synced,
            lastSyncedAt: _clock.nowUtc(),
            lastReport: lastResult.valueOrNull,
          ),
        );
      } else {
        _consecutiveFailures++;
        _updateStatus(
          _statusNotifier.value.copyWith(
            state: HouseholdSyncState.error,
            phase: HouseholdSyncPhase.error,
            lastError: lastResult.failureOrNull,
            consecutiveFailures: _consecutiveFailures,
          ),
        );
        if (!_resyncRequested &&
            _hasActiveHousehold &&
            lastResult.failureOrNull is! PermissionFailure) {
          _scheduleBackoff();
        }
      }
    } while (_resyncRequested && !_disposed && _hasActiveHousehold);
    return lastResult;
  }

  void _scheduleBackoff() {
    if (_disposed || !_hasActiveHousehold) return;
    _backoffTimer?.cancel();
    final exponent = min(_consecutiveFailures - 1, 10);
    final delayMs = min(
      _initialBackoff.inMilliseconds * (1 << exponent),
      _maxBackoff.inMilliseconds,
    );
    _backoffTimer = Timer(Duration(milliseconds: delayMs), () {
      _backoffTimer = null;
      if (!_disposed && _hasActiveHousehold) unawaited(syncNow());
    });
  }

  void _updateStatus(HouseholdSyncStatus next) {
    if (_disposed || _statusNotifier.value == next) return;
    _statusNotifier.value = next;
    if (!_statusController.isClosed) _statusController.add(next);
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _debounceTimer?.cancel();
    _backoffTimer?.cancel();
    await _householdSub?.cancel();
    await _tableUpdatesSub?.cancel();
    await _batchAppliedSub?.cancel();
    await _peersSub?.cancel();
    _statusNotifier.dispose();
    await _statusController.close();
  }
}

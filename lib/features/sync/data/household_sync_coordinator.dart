library;

import 'dart:async';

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
  final Future<Result<SyncReport, Failure>> Function() _syncRunner;
  final Clock _clock;

  final ValueNotifier<HouseholdSyncStatus> _statusNotifier = ValueNotifier(
    const HouseholdSyncStatus(),
  );
  final StreamController<HouseholdSyncStatus> _statusController =
      StreamController<HouseholdSyncStatus>.broadcast();

  StreamSubscription<Household?>? _householdSub;
  Future<Result<SyncReport, Failure>>? _inFlightSync;
  bool _started = false;
  bool _disposed = false;
  bool _hasActiveHousehold = false;
  bool _resyncRequested = false;

  HouseholdSyncCoordinator({
    required Stream<Household?> householdStream,
    required SyncTransportPort lanTransport,
    required Future<Result<SyncReport, Failure>> Function() syncRunner,
    required Stream<Set<String>> tableUpdates,
    required Stream<SyncAppliedEvent> onBatchApplied,
    SyncTableRegistry? tableRegistry,
    Clock clock = const SystemClock(),
    Duration debounceDuration = defaultDebounceDuration,
    Duration echoSuppressionWindow = defaultEchoSuppressionWindow,
    Duration initialBackoff = defaultInitialBackoff,
    Duration maxBackoff = defaultMaxBackoff,
    bool skipInitialTableUpdates = false,
  }) : _householdStream = householdStream,
       _lanTransport = lanTransport,
       _syncRunner = syncRunner,
       _clock = clock;

  factory HouseholdSyncCoordinator.fromDatabase({
    required Stream<Household?> householdStream,
    required SyncTransportPort lanTransport,
    required Future<Result<SyncReport, Failure>> Function() syncRunner,
    required AppDatabase database,
    required Stream<SyncAppliedEvent> onBatchApplied,
    SyncTableRegistry? tableRegistry,
    Clock clock = const SystemClock(),
    Duration debounceDuration = defaultDebounceDuration,
  }) => HouseholdSyncCoordinator(
    householdStream: householdStream,
    lanTransport: lanTransport,
    syncRunner: syncRunner,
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
  }

  void onAppResumed() {
    if (_disposed || !_hasActiveHousehold) return;
    unawaited(syncNow());
  }

  Future<Result<SyncReport, Failure>> syncNow() {
    if (_disposed) return Future.value(const Ok(SyncReport()));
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
    } else if (household == null && wasActive) {
      _resyncRequested = false;
      unawaited(_lanTransport.stop());
    }
  }

  Future<Result<SyncReport, Failure>> _runSyncLoop() async {
    Result<SyncReport, Failure> lastResult = const Ok(SyncReport());
    do {
      _resyncRequested = false;
      if (_disposed || !_hasActiveHousehold) return const Ok(SyncReport());
      _updateStatus(
        _statusNotifier.value.copyWith(state: HouseholdSyncState.syncing),
      );
      try {
        lastResult = await _syncRunner();
      } catch (_) {
        lastResult = const Err(NetworkFailure(isOffline: false));
      }
      if (_disposed) return lastResult;
      if (lastResult.isOk) {
        _updateStatus(
          HouseholdSyncStatus(
            state: HouseholdSyncState.idle,
            lastSyncedAt: _clock.nowUtc(),
            lastReport: lastResult.valueOrNull,
          ),
        );
      } else {
        _updateStatus(
          _statusNotifier.value.copyWith(
            state: HouseholdSyncState.error,
            lastError: lastResult.failureOrNull,
          ),
        );
      }
    } while (_resyncRequested && !_disposed && _hasActiveHousehold);
    return lastResult;
  }

  void _updateStatus(HouseholdSyncStatus next) {
    if (_disposed || _statusNotifier.value == next) return;
    _statusNotifier.value = next;
    if (!_statusController.isClosed) _statusController.add(next);
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _householdSub?.cancel();
    _statusNotifier.dispose();
    await _statusController.close();
  }
}

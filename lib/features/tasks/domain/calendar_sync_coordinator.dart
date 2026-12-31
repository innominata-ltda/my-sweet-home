import 'dart:async';

import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/settings/settings_repository.dart';
import 'package:my_sweet_home/core/time/clock.dart';

import 'models.dart';
import 'task_sync_service.dart';

/// Reactive state of background and manual Google Calendar synchronization.
class CalendarSyncStatus {
  final bool isSyncing;
  final DateTime? lastSyncedAt;
  final Failure? lastError;

  const CalendarSyncStatus({
    this.isSyncing = false,
    this.lastSyncedAt,
    this.lastError,
  });

  bool get hasError => lastError != null;

  CalendarSyncStatus copyWith({
    bool? isSyncing,
    DateTime? lastSyncedAt,
    Failure? lastError,
    bool clearError = false,
  }) => CalendarSyncStatus(
    isSyncing: isSyncing ?? this.isSyncing,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    lastError: clearError ? null : (lastError ?? this.lastError),
  );
}

/// Coordinates automatic, debounced, coalesced background Google Calendar syncs
/// on local task mutations and app resume, while isolating failures.
class CalendarSyncCoordinator {
  static const Duration defaultDebounceDuration = Duration(seconds: 3);
  static const Duration _baseBackoff = Duration(seconds: 30);
  static const Duration _maxBackoff = Duration(minutes: 15);

  final TaskSyncService _syncService;
  final SettingsRepository _settingsRepository;
  final Clock _clock;
  final Duration _debounceDuration;
  final _statusController = StreamController<CalendarSyncStatus>.broadcast();
  StreamSubscription<void>? _mutationSub;
  Timer? _debounceTimer;
  Future<Result<SyncReport, Failure>>? _inFlightSync;
  CalendarSyncStatus _status = const CalendarSyncStatus();
  bool _disposed = false, _suppressMutations = false, _pendingResync = false;
  int _consecutiveFailures = 0;
  DateTime? _nextRetryAt;
  bool _authRequired = false;

  CalendarSyncCoordinator({
    required TaskSyncService syncService,
    required SettingsRepository settingsRepository,
    Clock clock = const SystemClock(),
    Stream<void>? taskMutations,
    Duration debounceDuration = defaultDebounceDuration,
    bool skipInitial = false,
  }) : _syncService = syncService,
       _settingsRepository = settingsRepository,
       _clock = clock,
       _debounceDuration = debounceDuration {
    if (taskMutations != null) {
      final effective = skipInitial ? taskMutations.skip(1) : taskMutations;
      _mutationSub = effective.listen(
        (_) => onTaskMutated(),
        onError: (Object _, StackTrace _) {},
        cancelOnError: false,
      );
    }
  }

  CalendarSyncStatus get status => _status;

  Stream<CalendarSyncStatus> get statusStream => _statusController.stream;

  void _emitStatus(CalendarSyncStatus next) {
    _status = next;
    if (!_disposed && !_statusController.isClosed) _statusController.add(next);
  }

  /// Schedules a debounced silent sync when a local task changes,
  /// ignoring echoes emitted while [TaskSyncService.sync] applies remote changes.
  void onTaskMutated() {
    if (_disposed || _suppressMutations) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounceDuration, () {
      _debounceTimer = null;
      if (_disposed) return;
      unawaited(_runBackgroundSync());
    });
  }

  /// Triggers an immediate silent sync on app resume when enabled.
  Future<void> onAppResumed() async {
    if (_disposed) return;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    await _runBackgroundSync();
  }

  Future<void> _runBackgroundSync() async {
    if (_disposed || _authRequired) return;
    if (_nextRetryAt != null && _clock.nowUtc().isBefore(_nextRetryAt!)) {
      return;
    }
    final allowed = await _settingsRepository.isCloudBackupAllowed();
    if (!allowed || _disposed) return;
    await syncNow(interactive: false);
  }

  /// Runs a sync now, coalescing concurrent silent requests.
  Future<Result<SyncReport, Failure>> syncNow({bool interactive = true}) async {
    if (_disposed) {
      return const Err(CalendarFailure('CalendarSyncCoordinator disposed'));
    }
    if (interactive) {
      _consecutiveFailures = 0;
      _nextRetryAt = null;
      _authRequired = false;
    }
    while (_inFlightSync != null) {
      final inFlight = _inFlightSync!;
      if (!interactive) {
        _pendingResync = true;
        return inFlight;
      }
      await inFlight;
      if (_disposed) {
        return const Err(CalendarFailure('CalendarSyncCoordinator disposed'));
      }
    }

    final future = _performSync(interactive: interactive);
    _inFlightSync = future;
    return future;
  }

  Future<Result<SyncReport, Failure>> _performSync({
    required bool interactive,
  }) async {
    _suppressMutations = true;
    _emitStatus(_status.copyWith(isSyncing: true, clearError: interactive));
    try {
      final now = _clock.nowUtc();
      final res = await _syncService.sync(
        window: DateTimeRange(
          start: now.subtract(const Duration(days: 30)),
          end: now.add(const Duration(days: 90)),
        ),
        interactive: interactive,
      );
      if (res.isOk) {
        _consecutiveFailures = 0;
        _nextRetryAt = null;
        _authRequired = false;
        final syncedAt =
            await _settingsRepository.getCalendarLastSyncAt() ??
            _clock.nowUtc();
        _emitStatus(CalendarSyncStatus(lastSyncedAt: syncedAt));
      } else {
        final failure = res.failureOrNull!;
        if (!interactive) {
          if (failure is PermissionFailure) {
            _authRequired = true;
            _nextRetryAt = null;
          } else {
            _consecutiveFailures++;
            final shift = (_consecutiveFailures - 1).clamp(0, 10);
            var delay = _baseBackoff * (1 << shift);
            if (delay > _maxBackoff) delay = _maxBackoff;
            _nextRetryAt = _clock.nowUtc().add(delay);
          }
        }
        _emitStatus(_status.copyWith(isSyncing: false, lastError: failure));
      }
      return res;
    } catch (e) {
      final failure = CalendarFailure('Calendar sync error: $e');
      _emitStatus(_status.copyWith(isSyncing: false, lastError: failure));
      return Err(failure);
    } finally {
      await Future<void>.delayed(Duration.zero);
      _suppressMutations = false;
      _inFlightSync = null;
      if (_pendingResync && !_disposed) {
        _pendingResync = false;
        onTaskMutated();
      }
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    await _mutationSub?.cancel();
    await _statusController.close();
  }
}

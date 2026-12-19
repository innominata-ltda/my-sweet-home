import 'dart:async';

import 'package:my_sweet_home/core/diagnostics/diagnostic_log_port.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_port.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_theme.dart';
import 'package:my_sweet_home/core/settings/settings_repository.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/design_system/theme/app_palette.dart';

/// Builds the widget-specific JSON payload for a [HomeWidgetKind].
abstract interface class HomeWidgetSnapshotBuilder {
  /// Target widget kind produced by this builder.
  HomeWidgetKind get kind;

  /// Builds the JSON-compatible payload for [nowUtc], honoring [hideValues].
  ///
  /// Returning `null` skips publishing a snapshot for this cycle.
  Future<Map<String, Object?>?> buildPayload({
    required bool hideValues,
    required DateTime nowUtc,
  });
}

/// Coordinates building and publishing versioned snapshots to native widgets.
class HomeWidgetSyncCoordinator {
  /// Creates a sync coordinator over [widgetPort], [settingsRepository], and
  /// [clock] with the registered [builders].
  HomeWidgetSyncCoordinator({
    required this.widgetPort,
    required this.settingsRepository,
    required this.clock,
    List<HomeWidgetSnapshotBuilder> builders =
        const <HomeWidgetSnapshotBuilder>[],
    this.diagnosticLog,
  }) : _builders = List<HomeWidgetSnapshotBuilder>.unmodifiable(builders);

  /// Port used to persist snapshots and notify OS widgets.
  final HomeWidgetPort widgetPort;

  /// Settings repository queried for the `hideValues` privacy flag.
  final SettingsRepository settingsRepository;

  /// Clock providing UTC timestamps for generated snapshots.
  final Clock clock;

  /// Optional diagnostic log used to record isolated widget sync failures.
  final DiagnosticLogPort? diagnosticLog;

  final List<HomeWidgetSnapshotBuilder> _builders;

  Future<void>? _activeSyncAll;
  Completer<void>? _queuedSyncAllCompleter;

  /// Rebuilds and publishes snapshots for all registered builders.
  ///
  /// Overlapping calls are coalesced so at most one sync runs at a time and
  /// any concurrent callers share a single trailing rerun. Failures in
  /// individual builders or port calls are isolated so remaining widgets still
  /// synchronize.
  Future<void> syncAll() {
    if (_activeSyncAll == null) {
      return _startSyncAll();
    }
    final queued = _queuedSyncAllCompleter ??= Completer<void>();
    return queued.future;
  }

  Future<void> _startSyncAll() {
    late final Future<void> run;
    run = _syncBuilders(_builders).whenComplete(() {
      if (!identical(_activeSyncAll, run)) return;
      _activeSyncAll = null;
      final queued = _queuedSyncAllCompleter;
      if (queued != null) {
        _queuedSyncAllCompleter = null;
        _startSyncAll().then(queued.complete, onError: queued.completeError);
      }
    });
    _activeSyncAll = run;
    return run;
  }

  /// Rebuilds and publishes snapshots for builders matching [kind].
  Future<void> syncKind(HomeWidgetKind kind) {
    final matching = _builders
        .where((builder) => builder.kind == kind)
        .toList(growable: false);
    return _syncBuilders(matching);
  }

  /// Persists resolved light/dark theme tokens for [palette] and notifies all
  /// registered home screen widget kinds to refresh.
  Future<void> syncTheme(AppPalette palette) async {
    const origin = 'home_widgets.sync.theme';
    final nowUtc = clock.nowUtc().toUtc();
    try {
      final theme = HomeWidgetTheme.fromPalette(palette);
      final saved = await widgetPort.saveWidgetData<String>(
        HomeWidgetTheme.storageKey,
        theme.toJsonString(),
      );
      if (!saved) {
        await _recordDiagnostic(
          atUtc: nowUtc,
          origin: origin,
          error: StateError('saveWidgetData returned false for widget theme'),
        );
        return;
      }
      await Future.wait(
        HomeWidgetKind.values.map(
          (kind) => widgetPort.updateWidget(
            androidName: kind.androidProviderName,
            iOSName: kind.iOSKindName,
          ),
        ),
      );
    } on Object catch (error, stack) {
      await _recordDiagnostic(
        atUtc: nowUtc,
        origin: origin,
        error: error,
        stack: stack,
      );
    }
  }

  Future<void> _syncBuilders(List<HomeWidgetSnapshotBuilder> builders) async {
    if (builders.isEmpty) return;
    final hideValues = await _readHideValuesSafely();
    final nowUtc = clock.nowUtc().toUtc();
    await Future.wait(
      builders.map(
        (builder) =>
            _syncBuilder(builder, hideValues: hideValues, nowUtc: nowUtc),
      ),
    );
  }

  Future<bool> _readHideValuesSafely() async {
    try {
      return await settingsRepository.isHideValuesEnabled();
    } on Object {
      // Fail closed so financial amounts stay masked if settings cannot be read.
      return true;
    }
  }

  Future<void> _syncBuilder(
    HomeWidgetSnapshotBuilder builder, {
    required bool hideValues,
    required DateTime nowUtc,
  }) async {
    final kind = builder.kind;
    final origin = 'home_widgets.sync.${kind.name}';
    try {
      final payload = await builder.buildPayload(
        hideValues: hideValues,
        nowUtc: nowUtc,
      );
      if (payload == null) return;

      final snapshot = HomeWidgetSnapshot(
        updatedAtUtc: nowUtc,
        hideValues: hideValues,
        payload: payload,
      );
      final saved = await widgetPort.saveWidgetData<String>(
        kind.storageKey,
        snapshot.toJsonString(),
      );
      if (!saved) {
        await _recordDiagnostic(
          atUtc: nowUtc,
          origin: origin,
          error: StateError('saveWidgetData returned false'),
        );
        return;
      }

      await widgetPort.updateWidget(
        androidName: kind.androidProviderName,
        iOSName: kind.iOSKindName,
      );
    } on Object catch (error, stack) {
      await _recordDiagnostic(
        atUtc: nowUtc,
        origin: origin,
        error: error,
        stack: stack,
      );
    }
  }

  Future<void> _recordDiagnostic({
    required DateTime atUtc,
    required String origin,
    required Object error,
    StackTrace? stack,
  }) async {
    final log = diagnosticLog;
    if (log == null) return;
    try {
      await log.record(
        DiagnosticEntry.fromError(
          atUtc: atUtc,
          level: DiagnosticLevel.warning,
          origin: origin,
          error: error,
          stack: stack,
        ),
      );
    } on Object {
      // Isolate diagnostic log failures so widget synchronization stays safe.
    }
  }
}

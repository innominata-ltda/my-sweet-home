import 'package:my_sweet_home/core/home_widgets/home_widget_port.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/settings/settings_repository.dart';
import 'package:my_sweet_home/core/time/clock.dart';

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
  }) : _builders = List<HomeWidgetSnapshotBuilder>.unmodifiable(builders);

  /// Port used to persist snapshots and notify OS widgets.
  final HomeWidgetPort widgetPort;

  /// Settings repository queried for the `hideValues` privacy flag.
  final SettingsRepository settingsRepository;

  /// Clock providing UTC timestamps for generated snapshots.
  final Clock clock;

  final List<HomeWidgetSnapshotBuilder> _builders;

  /// Rebuilds and publishes snapshots for all registered builders.
  ///
  /// Failures in individual builders or port calls are isolated so remaining
  /// widgets still synchronize.
  Future<void> syncAll() async {
    if (_builders.isEmpty) return;
    final hideValues = await _readHideValuesSafely();
    final nowUtc = clock.nowUtc().toUtc();
    for (final builder in _builders) {
      await _syncBuilder(builder, hideValues: hideValues, nowUtc: nowUtc);
    }
  }

  /// Rebuilds and publishes snapshots for builders matching [kind].
  Future<void> syncKind(HomeWidgetKind kind) async {
    final matching = _builders
        .where((builder) => builder.kind == kind)
        .toList(growable: false);
    if (matching.isEmpty) return;

    final hideValues = await _readHideValuesSafely();
    final nowUtc = clock.nowUtc().toUtc();
    for (final builder in matching) {
      await _syncBuilder(builder, hideValues: hideValues, nowUtc: nowUtc);
    }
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
      final kind = builder.kind;
      final saved = await widgetPort.saveWidgetData<String>(
        kind.storageKey,
        snapshot.toJsonString(),
      );
      if (!saved) return;

      await widgetPort.updateWidget(
        androidName: kind.androidProviderName,
        iOSName: kind.iOSKindName,
      );
    } on Object {
      // Isolate builder and platform failures so other widgets still update.
    }
  }
}

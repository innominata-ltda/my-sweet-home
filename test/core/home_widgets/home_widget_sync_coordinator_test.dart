import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/diagnostics/diagnostic_log_port.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_theme.dart';
import 'package:my_sweet_home/design_system/theme/app_palette.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_diagnostic_log.dart';
import '../../fakes/fake_home_widget_port.dart';
import '../../fakes/fake_settings_repository.dart';

typedef _PayloadFn = Future<Map<String, Object?>?> Function({
  required bool hideValues,
  required DateTime nowUtc,
});

class _StubBuilder implements HomeWidgetSnapshotBuilder {
  _StubBuilder(this.kind, this._build);

  @override
  final HomeWidgetKind kind;
  final _PayloadFn _build;

  @override
  Future<Map<String, Object?>?> buildPayload({
    required bool hideValues,
    required DateTime nowUtc,
  }) => _build(hideValues: hideValues, nowUtc: nowUtc);
}

class _ThrowHideValuesSettings extends FakeSettingsRepository {
  @override
  Future<bool> isHideValuesEnabled() =>
      Future<bool>.error(StateError('settings unavailable'));
}

class _ConditionalSavePort extends FakeHomeWidgetPort {
  _ConditionalSavePort(this.failKey);

  final String failKey;

  @override
  Future<bool> saveWidgetData<T>(String key, T? value) => key == failKey
      ? Future<bool>.error(StateError('write failed'))
      : super.saveWidgetData<T>(key, value);
}

class _ThrowingDiagnosticLog implements DiagnosticLogPort {
  @override
  Future<void> record(DiagnosticEntry entry) =>
      Future<void>.error(StateError('log disk full'));

  @override
  Future<List<DiagnosticEntry>> entries() async => const <DiagnosticEntry>[];

  @override
  Future<void> wipe() async {}
}

void main() {
  final fixedNow = DateTime.utc(2026, 12, 1, 18, 30);

  _StubBuilder monthBalanceBuilder() => _StubBuilder(
    HomeWidgetKind.monthBalance,
    ({required hideValues, required nowUtc}) async => {
      'amount': HomeWidgetPrivacyMask.formatOrMask(
        r'R$ 1.250,00',
        hideValues: hideValues,
      ),
    },
  );

  _StubBuilder todayTasksBuilder() => _StubBuilder(
    HomeWidgetKind.todayTasks,
    ({required hideValues, required nowUtc}) async => {'pendingCount': 3},
  );

  HomeWidgetSyncCoordinator makeCoordinator({
    FakeHomeWidgetPort? port,
    FakeSettingsRepository? settings,
    FakeClock? clock,
    List<HomeWidgetSnapshotBuilder> builders = const [],
    DiagnosticLogPort? diagnosticLog,
  }) {
    final effectivePort = port ?? FakeHomeWidgetPort();
    addTearDown(effectivePort.dispose);
    return HomeWidgetSyncCoordinator(
      widgetPort: effectivePort,
      settingsRepository: settings ?? FakeSettingsRepository(),
      clock: clock ?? FakeClock(fixedNow),
      builders: builders,
      diagnosticLog: diagnosticLog,
    );
  }

  HomeWidgetSnapshot? readSnapshot(FakeHomeWidgetPort port, HomeWidgetKind k) =>
      HomeWidgetSnapshot.tryFromJsonString(port.data[k.storageKey] as String?);

  test('publishes unmasked then masked snapshots', () async {
    final port = FakeHomeWidgetPort();
    final settings = FakeSettingsRepository();
    final clock = FakeClock(fixedNow);
    final coordinator = makeCoordinator(
      port: port,
      settings: settings,
      clock: clock,
      builders: [monthBalanceBuilder(), todayTasksBuilder()],
    );

    await coordinator.syncAll();
    final unmasked = readSnapshot(port, HomeWidgetKind.monthBalance)!;
    expect(unmasked.hideValues, isFalse);
    expect(unmasked.updatedAtUtc, fixedNow);
    expect(unmasked.payload['amount'], r'R$ 1.250,00');
    expect(port.updatedAndroidNames, [
      HomeWidgetKind.monthBalance.androidProviderName,
      HomeWidgetKind.todayTasks.androidProviderName,
    ]);

    await settings.setHideValuesEnabled(true);
    clock.advance(const Duration(minutes: 5));
    await coordinator.syncAll();

    final rawMasked = port.data[HomeWidgetKind.monthBalance.storageKey];
    final masked = readSnapshot(port, HomeWidgetKind.monthBalance)!;
    expect(masked.hideValues, isTrue);
    expect(masked.payload['amount'], HomeWidgetPrivacyMask.maskedValue);
    expect(rawMasked, isNot(contains('1.250,00')));
  });

  test('syncKind filters matching builders and handles empty match', () async {
    final port = FakeHomeWidgetPort();
    final coordinator = makeCoordinator(
      port: port,
      builders: [monthBalanceBuilder(), todayTasksBuilder()],
    );

    await coordinator.syncKind(HomeWidgetKind.stockAlert);
    expect(port.data, isEmpty);
    expect(port.updateCallCount, 0);

    await coordinator.syncKind(HomeWidgetKind.todayTasks);
    expect(port.data.keys, [HomeWidgetKind.todayTasks.storageKey]);
    expect(port.updatedAndroidNames, [
      HomeWidgetKind.todayTasks.androidProviderName,
    ]);
    expect(port.updatedIOSNames, [HomeWidgetKind.todayTasks.iOSKindName]);
  });

  test('syncAll no-ops when builders list is empty', () async {
    final port = FakeHomeWidgetPort();
    await makeCoordinator(
      port: port,
      settings: _ThrowHideValuesSettings(),
    ).syncAll();
    expect(port.data, isEmpty);
    expect(port.updateCallCount, 0);
  });

  test('skips null payloads and skips update when save fails', () async {
    final port = FakeHomeWidgetPort()..saveResult = false;
    final coordinator = makeCoordinator(
      port: port,
      builders: [
        _StubBuilder(
          HomeWidgetKind.dueBills,
          ({required hideValues, required nowUtc}) async => null,
        ),
        todayTasksBuilder(),
      ],
    );

    await coordinator.syncAll();
    expect(port.data.containsKey(HomeWidgetKind.dueBills.storageKey), isFalse);
    expect(port.data.containsKey(HomeWidgetKind.todayTasks.storageKey), isTrue);
    expect(port.updateCallCount, 0);
  });

  test('fails closed with hideValues=true when settings throws', () async {
    final port = FakeHomeWidgetPort();
    final coordinator = makeCoordinator(
      port: port,
      settings: _ThrowHideValuesSettings(),
      builders: [monthBalanceBuilder()],
    );

    await coordinator.syncAll();
    final snapshot = readSnapshot(port, HomeWidgetKind.monthBalance)!;
    expect(snapshot.hideValues, isTrue);
    expect(snapshot.payload['amount'], HomeWidgetPrivacyMask.maskedValue);
  });

  test(
    'isolates failing builders and port exceptions and logs diagnostics',
    () async {
      final port = _ConditionalSavePort(HomeWidgetKind.dueBills.storageKey);
      final log = FakeDiagnosticLog();
      final coordinator = makeCoordinator(
        port: port,
        diagnosticLog: log,
        builders: [
          _StubBuilder(
            HomeWidgetKind.quickActions,
            ({required hideValues, required nowUtc}) =>
                Future<Map<String, Object?>?>.error(StateError('builder boom')),
          ),
          _StubBuilder(
            HomeWidgetKind.dueBills,
            ({required hideValues, required nowUtc}) async => {'count': 1},
          ),
          todayTasksBuilder(),
        ],
      );

      await coordinator.syncAll();
      expect(port.data.keys, [HomeWidgetKind.todayTasks.storageKey]);
      expect(port.updateCallCount, 1);

      port.throwOnUpdate = true;
      await expectLater(
        coordinator.syncKind(HomeWidgetKind.todayTasks),
        completes,
      );

      final recorded = await log.entries();
      expect(recorded.length, 3);
      expect(recorded[0].origin, 'home_widgets.sync.quickActions');
      expect(recorded[0].errorType, 'StateError');
      expect(recorded[0].level, DiagnosticLevel.warning);
      expect(recorded[0].atUtc, fixedNow);
      expect(recorded[1].origin, 'home_widgets.sync.dueBills');
      expect(recorded[1].errorType, 'StateError');
      expect(recorded[2].origin, 'home_widgets.sync.todayTasks');
      expect(recorded[2].errorType, '_Exception');
    },
  );

  test('logs diagnostic warning when saveWidgetData returns false and isolates log failure', () async {
    final port = FakeHomeWidgetPort()..saveResult = false;
    final log = FakeDiagnosticLog();
    await makeCoordinator(
      port: port,
      diagnosticLog: log,
      builders: [todayTasksBuilder()],
    ).syncAll();

    final entries = await log.entries();
    expect(entries.length, 1);
    expect(entries.single.origin, 'home_widgets.sync.todayTasks');
    expect(entries.single.level, DiagnosticLevel.warning);
    expect(entries.single.errorType, 'StateError');
    expect(entries.single.atUtc, fixedNow);

    await expectLater(
      makeCoordinator(
        port: FakeHomeWidgetPort()..saveResult = false,
        diagnosticLog: _ThrowingDiagnosticLog(),
        builders: [todayTasksBuilder()],
      ).syncAll(),
      completes,
    );
  });

  test('executes all builders concurrently while isolating failures', () async {
    final port = FakeHomeWidgetPort();
    final log = FakeDiagnosticLog();
    final allStarted = Completer<void>();
    final releaseGate = Completer<void>();
    var startedCount = 0;

    final kinds = HomeWidgetKind.values.take(9).toList(growable: false);
    final builders = <HomeWidgetSnapshotBuilder>[
      for (final kind in kinds)
        _StubBuilder(kind, ({required hideValues, required nowUtc}) async {
          startedCount++;
          if (startedCount == kinds.length && !allStarted.isCompleted) {
            allStarted.complete();
          }
          await releaseGate.future;
          if (kind == HomeWidgetKind.dueBills) {
            throw StateError('concurrent builder failure');
          }
          return <String, Object?>{'kind': kind.name};
        }),
    ];

    final coordinator = makeCoordinator(
      port: port,
      diagnosticLog: log,
      builders: builders,
    );

    final syncFuture = coordinator.syncAll();
    // If builders ran sequentially, the 2nd builder would never start until
    // the 1st resolved releaseGate.
    await allStarted.future.timeout(const Duration(seconds: 1));
    expect(startedCount, kinds.length);

    releaseGate.complete();
    await syncFuture;

    expect(port.updateCallCount, kinds.length - 1);
    expect(port.data.containsKey(HomeWidgetKind.dueBills.storageKey), isFalse);
    final entries = await log.entries();
    expect(entries.length, 1);
    expect(entries.single.origin, 'home_widgets.sync.dueBills');
  });

  test('coalesces overlapping syncAll calls into one trailing rerun', () async {
    final port = FakeHomeWidgetPort();
    var buildCount = 0;
    var activeBuilds = 0;
    var maxConcurrentBuilds = 0;
    Completer<void> firstGate = Completer<void>();

    final coordinator = makeCoordinator(
      port: port,
      builders: [
        _StubBuilder(HomeWidgetKind.todayTasks, ({
          required hideValues,
          required nowUtc,
        }) async {
          buildCount++;
          activeBuilds++;
          if (activeBuilds > maxConcurrentBuilds) {
            maxConcurrentBuilds = activeBuilds;
          }
          if (buildCount == 1) {
            await firstGate.future;
          }
          activeBuilds--;
          return <String, Object?>{'run': buildCount};
        }),
      ],
    );

    final first = coordinator.syncAll();
    // Allow _readHideValuesSafely() to resolve and enter buildPayload().
    await Future<void>.delayed(Duration.zero);
    expect(buildCount, 1);

    final second = coordinator.syncAll();
    final third = coordinator.syncAll();

    firstGate.complete();
    await Future.wait([first, second, third]);

    // First run + 1 coalesced trailing rerun for second & third callers.
    expect(buildCount, 2);
    expect(maxConcurrentBuilds, 1);
    expect(port.updateCallCount, 2);

    // Subsequent syncAll after completion runs normally.
    await coordinator.syncAll();
    expect(buildCount, 3);
    expect(port.updateCallCount, 3);
  });

  group('syncTheme', () {
    test('persists theme JSON and refreshes all widget kinds', () async {
      final port = FakeHomeWidgetPort();
      final coordinator = makeCoordinator(port: port, builders: const []);

      await coordinator.syncTheme(AppPalette.lavender);

      final raw = port.data[HomeWidgetTheme.storageKey] as String?;
      final parsed = HomeWidgetTheme.tryFromJsonString(raw);
      expect(parsed, isNotNull);
      expect(parsed!.paletteId, AppPalette.lavender.id);
      expect(port.updateCallCount, HomeWidgetKind.values.length);
      expect(
        port.updatedAndroidNames.toSet(),
        HomeWidgetKind.values.map((k) => k.androidProviderName).toSet(),
      );
    });

    test(
      'records diagnostic and skips updates when save returns false',
      () async {
        final port = FakeHomeWidgetPort()..saveResult = false;
        final log = FakeDiagnosticLog();
        final coordinator = makeCoordinator(
          port: port,
          diagnosticLog: log,
          builders: const [],
        );

        await coordinator.syncTheme(AppPalette.mint);

        expect(port.updateCallCount, 0);
        final entries = await log.entries();
        expect(entries, hasLength(1));
        expect(entries.single.origin, 'home_widgets.sync.theme');
      },
    );

    test('isolates saveWidgetData errors via diagnosticLog', () async {
      final port = _ConditionalSavePort(HomeWidgetTheme.storageKey);
      final log = FakeDiagnosticLog();
      final coordinator = makeCoordinator(
        port: port,
        diagnosticLog: log,
        builders: const [],
      );

      await coordinator.syncTheme(AppPalette.rose);

      expect(port.updateCallCount, 0);
      final entries = await log.entries();
      expect(entries, hasLength(1));
      expect(entries.single.origin, 'home_widgets.sync.theme');
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';

import '../../fakes/fake_clock.dart';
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
  }) => HomeWidgetSyncCoordinator(
    widgetPort: port ?? FakeHomeWidgetPort(),
    settingsRepository: settings ?? FakeSettingsRepository(),
    clock: clock ?? FakeClock(fixedNow),
    builders: builders,
  );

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

  test('isolates failing builders and port exceptions', () async {
    final port = _ConditionalSavePort(HomeWidgetKind.dueBills.storageKey);
    final coordinator = makeCoordinator(
      port: port,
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
  });
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/home_widgets/adapters/home_widget_adapter.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_action_dispatcher.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_diagnostic_log.dart';
import '../../fakes/fake_home_widget_port.dart';
import '../../fakes/fake_settings_repository.dart';

class _TestSnapshotBuilder implements HomeWidgetSnapshotBuilder {
  @override
  HomeWidgetKind get kind => HomeWidgetKind.economyGoal;

  @override
  Future<Map<String, Object?>?> buildPayload({
    required bool hideValues,
    required DateTime nowUtc,
  }) async => <String, Object?>{
    'target': HomeWidgetPrivacyMask.formatOrMask(
      r'R$ 500,00',
      hideValues: hideValues,
    ),
  };
}

void main() {
  group('home_widget_providers', () {
    test('provides default adapter, dispatcher, builders, and coordinator', () {
      final container = ProviderContainer(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(
            FakeSettingsRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(homeWidgetDiagnosticLogProvider), isNull);
      expect(container.read(homeWidgetPortProvider), isA<HomeWidgetAdapter>());
      expect(
        container.read(homeWidgetActionDispatcherProvider),
        isA<HomeWidgetActionDispatcher>(),
      );
      expect(
        container.read(homeWidgetActionDispatcherProvider).onRefreshWidget,
        isNotNull,
      );
      expect(container.read(homeWidgetSnapshotBuildersProvider), isEmpty);
      expect(
        container.read(homeWidgetSyncCoordinatorProvider),
        isA<HomeWidgetSyncCoordinator>(),
      );
    });

    test(
      'wires overridden port, settings, clock, diagnosticLog, and builders',
      () async {
        final fakePort = FakeHomeWidgetPort();
        addTearDown(fakePort.dispose);
        final fakeSettings = FakeSettingsRepository(hideValuesEnabled: true);
        final fakeLog = FakeDiagnosticLog();
        final fixedNow = DateTime.utc(2026, 12, 1, 20, 0);
        final container = ProviderContainer(
          overrides: [
            homeWidgetPortProvider.overrideWithValue(fakePort),
            settingsRepositoryProvider.overrideWithValue(fakeSettings),
            clockProvider.overrideWithValue(FakeClock(fixedNow)),
            homeWidgetDiagnosticLogProvider.overrideWithValue(fakeLog),
            homeWidgetSnapshotBuildersProvider.overrideWithValue(
              <HomeWidgetSnapshotBuilder>[_TestSnapshotBuilder()],
            ),
          ],
        );
        addTearDown(container.dispose);

        final coordinator = container.read(homeWidgetSyncCoordinatorProvider);
        expect(coordinator.diagnosticLog, same(fakeLog));
        await coordinator.syncAll();

        final raw =
            fakePort.data[HomeWidgetKind.economyGoal.storageKey] as String?;
        final snapshot = HomeWidgetSnapshot.tryFromJsonString(raw);
        expect(snapshot, isNotNull);
        expect(snapshot!.updatedAtUtc, fixedNow);
        expect(snapshot.hideValues, isTrue);
        expect(snapshot.payload['target'], HomeWidgetPrivacyMask.maskedValue);

        fakePort.throwOnUpdate = true;
        await coordinator.syncKind(HomeWidgetKind.economyGoal);
        final entries = await fakeLog.entries();
        expect(entries.length, 1);
        expect(entries.single.origin, 'home_widgets.sync.economyGoal');
      },
    );

    test(
      'wires homeWidgetDiagnosticLogProvider and clock into default adapter',
      () {
        final fakeLog = FakeDiagnosticLog();
        final fixedNow = DateTime.utc(2026, 12, 1, 22, 0);
        final container = ProviderContainer(
          overrides: [
            homeWidgetDiagnosticLogProvider.overrideWithValue(fakeLog),
            clockProvider.overrideWithValue(FakeClock(fixedNow)),
            settingsRepositoryProvider.overrideWithValue(
              FakeSettingsRepository(),
            ),
          ],
        );
        addTearDown(container.dispose);

        final adapter =
            container.read(homeWidgetPortProvider) as HomeWidgetAdapter;
        expect(adapter.diagnosticLog, same(fakeLog));
        expect(adapter.clock.nowUtc(), fixedNow);
      },
    );
  });
}

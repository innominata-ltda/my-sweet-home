import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_diagnostic_log.dart';
import '../../fakes/fake_home_widget_port.dart';
import '../../fakes/fake_settings_repository.dart';

class _DynamicBuilder implements HomeWidgetSnapshotBuilder {
  _DynamicBuilder(this.kind, this._build);

  @override
  final HomeWidgetKind kind;
  final Map<String, Object?> Function() _build;

  @override
  Future<Map<String, Object?>?> buildPayload({
    required bool hideValues,
    required DateTime nowUtc,
  }) async => _build();
}

void main() {
  test(
    'action dispatcher executes action and triggers syncKind on coordinator',
    () async {
      final fakePort = FakeHomeWidgetPort();
      addTearDown(fakePort.dispose);
      final fakeLog = FakeDiagnosticLog();
      final clock = FakeClock(DateTime.utc(2026, 12, 1, 21, 15));
      var pendingCount = 2;

      final container = ProviderContainer(
        overrides: [
          homeWidgetPortProvider.overrideWithValue(fakePort),
          settingsRepositoryProvider.overrideWithValue(
            FakeSettingsRepository(),
          ),
          clockProvider.overrideWithValue(clock),
          homeWidgetDiagnosticLogProvider.overrideWithValue(fakeLog),
          homeWidgetSnapshotBuildersProvider.overrideWithValue(
            <HomeWidgetSnapshotBuilder>[
              _DynamicBuilder(
                HomeWidgetKind.todayTasks,
                () => <String, Object?>{'pendingCount': pendingCount},
              ),
              _DynamicBuilder(
                HomeWidgetKind.monthBalance,
                () => const <String, Object?>{'amount': r'R$ 100,00'},
              ),
            ],
          ),
        ],
      );
      addTearDown(container.dispose);

      final dispatcher = container.read(homeWidgetActionDispatcherProvider);
      dispatcher.register('tasks', 'complete', (action) async {
        if (action.params['id'] == 't-1') {
          pendingCount--;
        }
      }, refreshKind: HomeWidgetKind.todayTasks);

      final handled = await dispatcher.dispatch(
        Uri.parse('mshwidget://action/tasks/complete?id=t-1'),
      );

      expect(handled, isTrue);
      expect(pendingCount, 1);
      expect(fakePort.updatedAndroidNames, <String>[
        HomeWidgetKind.todayTasks.androidProviderName,
      ]);
      expect(
        fakePort.data.containsKey(HomeWidgetKind.monthBalance.storageKey),
        isFalse,
      );

      final snapshot = HomeWidgetSnapshot.tryFromJsonString(
        fakePort.data[HomeWidgetKind.todayTasks.storageKey] as String?,
      );
      expect(snapshot, isNotNull);
      expect(snapshot!.payload['pendingCount'], 1);
      expect(snapshot.updatedAtUtc, DateTime.utc(2026, 12, 1, 21, 15));

      fakePort.throwOnUpdate = true;
      clock.advance(const Duration(minutes: 1));
      final handledWithRefreshError = await dispatcher.dispatch(
        Uri.parse('mshwidget://action/tasks/complete?id=t-1'),
      );
      expect(handledWithRefreshError, isTrue);
      expect(pendingCount, 0);
      final entries = await fakeLog.entries();
      expect(entries.length, 1);
      expect(entries.single.origin, 'home_widgets.sync.todayTasks');
    },
  );
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_sweet_home/app/app.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_background.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_theme.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';

import '../fakes/fake_clock.dart';
import '../fakes/fake_home_widget_port.dart';
import '../fakes/fake_settings_repository.dart';

class _TestWidgetBuilder implements HomeWidgetSnapshotBuilder {
  @override
  HomeWidgetKind get kind => HomeWidgetKind.todayTasks;

  @override
  Future<Map<String, Object?>?> buildPayload({
    required bool hideValues,
    required DateTime nowUtc,
  }) async => const <String, Object?>{'pendingCount': 2};
}

class _FailingWidgetPort extends FakeHomeWidgetPort {
  final StreamController<Uri?> _errorStream =
      StreamController<Uri?>.broadcast();

  @override
  Future<Uri?> initiallyLaunchedFromHomeWidget() =>
      Future<Uri?>.error(StateError('initial launch failure'));

  @override
  Stream<Uri?> get widgetClicked => _errorStream.stream;

  void emitError(Object error) => _errorStream.addError(error);

  @override
  Future<void> dispose() async {
    await _errorStream.close();
    await super.dispose();
  }
}

GoRouter _buildTestRouter() => GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (_, _) => const Scaffold(body: Text('Home')),
    ),
    GoRoute(
      path: '/contas',
      builder: (_, _) => const Scaffold(body: Text('Bills')),
    ),
    GoRoute(
      path: '/tarefas',
      builder: (_, _) => const Scaffold(body: Text('Tasks')),
    ),
  ],
);

Future<GoRouter> _pumpApp(
  WidgetTester tester, {
  List<Override> overrides = const [],
}) async {
  final router = _buildTestRouter();
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MySweetHomeApp(router: router),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  tearDown(() => setHomeWidgetBackgroundHandler(null));

  group('MySweetHomeApp home widget lifecycle and click wiring', () {
    testWidgets(
      'syncs on boot and resume and registers interactivity callback',
      (tester) async {
        final fakePort = FakeHomeWidgetPort();
        addTearDown(fakePort.dispose);

        await _pumpApp(
          tester,
          overrides: [
            homeWidgetPortProvider.overrideWithValue(fakePort),
            settingsRepositoryProvider.overrideWithValue(
              FakeSettingsRepository(),
            ),
            clockProvider.overrideWithValue(
              FakeClock(DateTime.utc(2026, 12, 1, 19, 0)),
            ),
            homeWidgetSnapshotBuildersProvider.overrideWithValue(
              <HomeWidgetSnapshotBuilder>[_TestWidgetBuilder()],
            ),
          ],
        );

        expect(fakePort.registeredCallback, same(homeWidgetBackgroundCallback));
        expect(fakePort.updateCallCount, HomeWidgetKind.values.length + 1);
        expect(fakePort.data.containsKey(HomeWidgetTheme.storageKey), isTrue);
        expect(
          fakePort.data.containsKey(HomeWidgetKind.todayTasks.storageKey),
          isTrue,
        );

        for (final state in const [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await tester.pumpAndSettle();

        expect(fakePort.updateCallCount, HomeWidgetKind.values.length + 3);
      },
    );

    testWidgets(
      'routes cold-launch initiallyLaunchedFromHomeWidget URI via router',
      (tester) async {
        final fakePort = FakeHomeWidgetPort(
          initialUri: Uri.parse('mshwidget://bills'),
        );
        addTearDown(fakePort.dispose);

        await _pumpApp(
          tester,
          overrides: [homeWidgetPortProvider.overrideWithValue(fakePort)],
        );

        expect(find.text('Bills'), findsOneWidget);
      },
    );

    testWidgets(
      'routes widgetClicked URIs, ignores non-navigation URIs, and cancels sub on dispose',
      (tester) async {
        final fakePort = FakeHomeWidgetPort();
        addTearDown(fakePort.dispose);

        await _pumpApp(
          tester,
          overrides: [homeWidgetPortProvider.overrideWithValue(fakePort)],
        );
        expect(find.text('Home'), findsOneWidget);

        fakePort.emitClick(Uri.parse('mshwidget://action/tasks/complete?id=1'));
        fakePort.emitClick(Uri.parse('https://example.com'));
        await tester.pumpAndSettle();
        expect(find.text('Home'), findsOneWidget);

        fakePort.emitClick(Uri.parse('mshwidget://tasks'));
        await tester.pumpAndSettle();
        expect(find.text('Tasks'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        fakePort.emitClick(Uri.parse('mshwidget://bills'));
        await tester.pump();
      },
    );

    testWidgets(
      'isolates missing overrides and throwing HomeWidgetPort cleanly',
      (tester) async {
        await _pumpApp(tester);
        expect(find.text('Home'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();

        final failingPort = _FailingWidgetPort()..throwOnRegister = true;
        addTearDown(failingPort.dispose);

        await _pumpApp(
          tester,
          overrides: [homeWidgetPortProvider.overrideWithValue(failingPort)],
        );
        failingPort.emitError(StateError('stream error'));
        await tester.pump();

        expect(find.text('Home'), findsOneWidget);
      },
    );

    testWidgets(
      'routes background actions via dispatcher while mounted and restores prior handler on dispose',
      (tester) async {
        final fakePort = FakeHomeWidgetPort();
        addTearDown(fakePort.dispose);

        var previousCalls = 0;
        Future<void> previousHandler(Uri? _) async {
          previousCalls++;
        }

        setHomeWidgetBackgroundHandler(previousHandler);
        var completedCount = 0;

        await _pumpApp(
          tester,
          overrides: [
            homeWidgetPortProvider.overrideWithValue(fakePort),
            settingsRepositoryProvider.overrideWithValue(
              FakeSettingsRepository(),
            ),
            clockProvider.overrideWithValue(
              FakeClock(DateTime.utc(2026, 12, 1, 19, 30)),
            ),
            homeWidgetSnapshotBuildersProvider.overrideWithValue(
              <HomeWidgetSnapshotBuilder>[_TestWidgetBuilder()],
            ),
          ],
        );

        expect(homeWidgetBackgroundHandler, isNot(same(previousHandler)));

        final container = ProviderScope.containerOf(
          tester.element(find.byType(MySweetHomeApp)),
        );
        container.read(homeWidgetActionDispatcherProvider).register(
          'tasks',
          'complete',
          (_) async {
            completedCount++;
          },
          refreshKind: HomeWidgetKind.todayTasks,
        );

        await homeWidgetBackgroundCallback(
          Uri.parse('mshwidget://action/tasks/complete?id=t-1'),
        );
        expect(completedCount, 1);
        expect(previousCalls, 0);
        expect(fakePort.updateCallCount, HomeWidgetKind.values.length + 2);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();

        expect(homeWidgetBackgroundHandler, same(previousHandler));
        await homeWidgetBackgroundCallback(
          Uri.parse('mshwidget://action/tasks/complete?id=t-2'),
        );
        expect(completedCount, 1);
        expect(previousCalls, 1);
      },
    );

    testWidgets('syncs home widgets when app transitions to paused', (
      tester,
    ) async {
      final fakePort = FakeHomeWidgetPort();
      addTearDown(fakePort.dispose);

      await _pumpApp(
        tester,
        overrides: [
          homeWidgetPortProvider.overrideWithValue(fakePort),
          settingsRepositoryProvider.overrideWithValue(
            FakeSettingsRepository(),
          ),
          clockProvider.overrideWithValue(
            FakeClock(DateTime.utc(2026, 12, 1, 19, 30)),
          ),
          homeWidgetSnapshotBuildersProvider.overrideWithValue(
            <HomeWidgetSnapshotBuilder>[_TestWidgetBuilder()],
          ),
        ],
      );

      final initialCalls = fakePort.updateCallCount;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      await tester.pump();

      expect(fakePort.updateCallCount, greaterThan(initialCalls));
    });

    testWidgets('syncs home widgets when app transitions to inactive', (
      tester,
    ) async {
      final fakePort = FakeHomeWidgetPort();
      addTearDown(fakePort.dispose);

      await _pumpApp(
        tester,
        overrides: [
          homeWidgetPortProvider.overrideWithValue(fakePort),
          settingsRepositoryProvider.overrideWithValue(
            FakeSettingsRepository(),
          ),
          clockProvider.overrideWithValue(
            FakeClock(DateTime.utc(2026, 12, 1, 19, 30)),
          ),
          homeWidgetSnapshotBuildersProvider.overrideWithValue(
            <HomeWidgetSnapshotBuilder>[_TestWidgetBuilder()],
          ),
        ],
      );

      final initialCalls = fakePort.updateCallCount;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      await tester.pump();

      expect(fakePort.updateCallCount, greaterThan(initialCalls));
    });
  });
}

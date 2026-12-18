import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/tasks/domain/calendar_gateway_port.dart';
import 'package:my_sweet_home/features/tasks/domain/calendar_sync_coordinator.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart';
import 'package:my_sweet_home/features/tasks/domain/repositories.dart';
import 'package:my_sweet_home/features/tasks/domain/sync_executor.dart';
import 'package:my_sweet_home/features/tasks/domain/task_sync_service.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/fake_settings_repository.dart';

class _MockGateway extends Mock implements CalendarGatewayPort {}

class _MockTaskRepo extends Mock implements TaskRepository {}

class _MockExecutor extends Mock implements SyncExecutor {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      DateTimeRange(
        start: DateTime.utc(2026, 1, 1),
        end: DateTime.utc(2026, 1, 2),
      ),
    );
    registerFallbackValue(
      const SyncPlan(toPush: [], toPull: [], conflicts: []),
    );
  });

  group('CalendarSyncCoordinator', () {
    late _MockGateway gateway;
    late _MockTaskRepo repository;
    late _MockExecutor executor;
    late FakeSettingsRepository settings;
    late FakeClock clock;
    late StreamController<void> mutations;

    setUp(() {
      gateway = _MockGateway();
      repository = _MockTaskRepo();
      executor = _MockExecutor();
      settings = FakeSettingsRepository(cloudBackupAllowed: true);
      clock = FakeClock(DateTime.utc(2026, 12, 18, 12, 0));
      mutations = StreamController<void>.broadcast();

      when(() => repository.allTasksForSync())
          .thenAnswer((_) async => const Ok(<Task>[]));
      when(() => executor.apply(any(), interactive: any(named: 'interactive')))
          .thenAnswer((_) async => const Ok(SyncReport()));
    });

    tearDown(() async {
      await mutations.close();
    });

    test(
      'debounces rapid mutations, skips initial, and runs silent sync',
      () async {
        final snapshotTime = DateTime.utc(2026, 12, 18, 12, 5);
        when(
          () => gateway.pull(
            any(),
            updatedMin: any(named: 'updatedMin'),
            interactive: any(named: 'interactive'),
          ),
        ).thenAnswer(
          (_) async => Ok(RemoteSnapshot(events: [], snapshotAt: snapshotTime)),
        );

        final coordinator = CalendarSyncCoordinator(
          syncService: TaskSyncService(
            gateway: gateway,
            repository: repository,
            executor: executor,
            settingsRepository: settings,
            clock: clock,
          ),
          settingsRepository: settings,
          clock: clock,
          taskMutations: mutations.stream,
          debounceDuration: const Duration(milliseconds: 40),
          skipInitial: true,
        );

        mutations.add(null); // skipped initial
        await Future<void>.delayed(const Duration(milliseconds: 70));
        verifyNever(
          () => gateway.pull(
            any(),
            updatedMin: any(named: 'updatedMin'),
            interactive: any(named: 'interactive'),
          ),
        );

        mutations.add(null);
        mutations.add(null);
        mutations.add(null);
        await Future<void>.delayed(const Duration(milliseconds: 90));

        verify(() => gateway.pull(any(), updatedMin: null, interactive: false))
            .called(1);
        expect(await settings.getCalendarLastSyncAt(), equals(snapshotTime));
        expect(coordinator.status.lastSyncedAt, equals(snapshotTime));
        await coordinator.dispose();
      },
    );

    test(
      'suppresses mutation echoes emitted while SyncExecutor applies changes',
      () async {
        when(
          () => gateway.pull(
            any(),
            updatedMin: any(named: 'updatedMin'),
            interactive: any(named: 'interactive'),
          ),
        ).thenAnswer(
          (_) async =>
              Ok(RemoteSnapshot(events: [], snapshotAt: clock.nowUtc())),
        );
        when(
          () => executor.apply(any(), interactive: any(named: 'interactive')),
        ).thenAnswer((_) async {
          mutations.add(null); // echo from writing synced tasks
          return const Ok(SyncReport());
        });

        final coordinator = CalendarSyncCoordinator(
          syncService: TaskSyncService(
            gateway: gateway,
            repository: repository,
            executor: executor,
            settingsRepository: settings,
            clock: clock,
          ),
          settingsRepository: settings,
          clock: clock,
          taskMutations: mutations.stream,
          debounceDuration: const Duration(milliseconds: 30),
        );

        await coordinator.onAppResumed();
        await Future<void>.delayed(const Duration(milliseconds: 70));

        verify(() => gateway.pull(any(), updatedMin: null, interactive: false))
            .called(1);
        await coordinator.dispose();
      },
    );

    test(
      'passes persisted lastSyncAt on subsequent sync and isolates errors',
      () async {
        final t1 = DateTime.utc(2026, 12, 18, 10, 0);
        await settings.setCalendarLastSyncAt(t1);
        when(
          () => gateway.pull(
            any(),
            updatedMin: any(named: 'updatedMin'),
            interactive: any(named: 'interactive'),
          ),
        ).thenAnswer(
          (_) async =>
              const Err(CalendarFailure('offline', isNetworkError: true)),
        );

        final coordinator = CalendarSyncCoordinator(
          syncService: TaskSyncService(
            gateway: gateway,
            repository: repository,
            executor: executor,
            settingsRepository: settings,
            clock: clock,
          ),
          settingsRepository: settings,
          clock: clock,
          debounceDuration: const Duration(milliseconds: 20),
        );

        await coordinator.onAppResumed();
        verify(() => gateway.pull(any(), updatedMin: t1, interactive: false))
            .called(1);
        expect(coordinator.status.hasError, isTrue);

        // Consent disabled -> no-op
        await settings.setCloudBackupAllowed(false);
        await coordinator.onAppResumed();
        verifyNoMoreInteractions(gateway);
        await coordinator.dispose();
      },
    );
  });
}

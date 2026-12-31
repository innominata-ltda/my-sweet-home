import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/app/notifications/notification_providers.dart';
import 'package:my_sweet_home/data/trash/drift_trash_policy.dart';
import 'package:my_sweet_home/features/tasks/data/task_dao.dart';
import 'package:my_sweet_home/features/tasks/domain/notifying_task_repository.dart';
import 'package:my_sweet_home/features/tasks/domain/repositories.dart';
import 'package:my_sweet_home/features/tasks/domain/task_sync_service.dart';
import 'package:my_sweet_home/features/tasks/domain/calendar_gateway_port.dart';
import 'package:my_sweet_home/features/tasks/domain/calendar_sync_coordinator.dart';
import 'package:my_sweet_home/features/tasks/domain/sync_executor.dart';
import 'package:my_sweet_home/features/tasks/data/adapters/google_calendar_adapter.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  final clock = ref.watch(clockProvider);
  final dao = TaskDao(
    db: ref.watch(databaseProvider),
    clock: clock,
    idGenerator: ref.watch(idGeneratorProvider),
    trashPolicy: DriftTrashPolicy(
      db: ref.watch(databaseProvider),
      clock: clock,
    ),
  );
  return NotifyingTaskRepository(
    inner: dao,
    scheduler: ref.watch(notificationSchedulerProvider),
    planner: taskReminderPlannerFor(
      ref.watch(notificationLocalizationsProvider),
    ),
    clock: clock,
  );
});

final calendarGatewayProvider = Provider<CalendarGatewayPort>((ref) {
  return GoogleCalendarAdapter(
    clock: ref.watch(clockProvider),
    secureStorage: ref.watch(secureStorageProvider),
  );
});

final taskSyncServiceProvider = Provider<TaskSyncService>((ref) {
  return TaskSyncService(
    gateway: ref.watch(calendarGatewayProvider),
    repository: ref.watch(taskRepositoryProvider),
    executor: DefaultSyncExecutor(
      gateway: ref.watch(calendarGatewayProvider),
      repository: ref.watch(taskRepositoryProvider),
      idGenerator: ref.watch(idGeneratorProvider),
      clock: ref.watch(clockProvider),
    ),
    settingsRepository: ref.watch(settingsRepositoryProvider),
    clock: ref.watch(clockProvider),
  );
});

final calendarSyncCoordinatorProvider = Provider<CalendarSyncCoordinator>((
  ref,
) {
  final db = ref.watch(databaseProvider);
  final coordinator = CalendarSyncCoordinator(
    syncService: ref.watch(taskSyncServiceProvider),
    settingsRepository: ref.watch(settingsRepositoryProvider),
    clock: ref.watch(clockProvider),
    taskMutations: db
        .tableUpdates()
        .where((updates) => updates.any((u) => u.table == 'tasks'))
        .map((_) {}),
  );
  ref.onDispose(() {
    unawaited(coordinator.dispose());
  });
  return coordinator;
});

final calendarSyncStatusProvider = StreamProvider<CalendarSyncStatus>((
  ref,
) async* {
  final coordinator = ref.watch(calendarSyncCoordinatorProvider);
  yield coordinator.currentStatus;
  yield* coordinator.statusStream;
});

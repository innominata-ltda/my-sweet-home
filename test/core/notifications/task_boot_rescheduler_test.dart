import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/notifications/local_notification_scheduler.dart';
import 'package:my_sweet_home/app/notifications/notification_providers.dart';
import 'package:my_sweet_home/core/notifications/scheduled_notification.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/core/settings/settings_repository.dart';
import 'package:my_sweet_home/features/bills/data/bills_repository_provider.dart';
import 'package:my_sweet_home/features/bills/domain/bill_payment_repository.dart';
import 'package:my_sweet_home/features/bills/domain/bill_repository.dart';
import 'package:my_sweet_home/features/tasks/data/task_repository_provider.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart';
import 'package:my_sweet_home/features/tasks/domain/repositories.dart';
import 'package:my_sweet_home/features/tasks/domain/task_boot_rescheduler.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/recording_scheduler.dart';

class _MockTaskRepository extends Mock implements TaskRepository {}

class _MockBillRepository extends Mock implements BillRepository {}

class _MockBillPaymentRepository extends Mock
    implements BillPaymentRepository {}

class _MockSettingsRepository extends Mock implements SettingsRepository {}

class _MockFlutterLocalNotificationsPlugin extends Mock
    implements FlutterLocalNotificationsPlugin {}

class _FailingScheduler extends RecordingScheduler {
  _FailingScheduler(this.failure);
  final Failure failure;

  @override
  Future<Result<void, Failure>> schedule(ScheduledNotification n) async =>
      Err(failure);
}

Task _makeTask({
  required String id,
  required String title,
  DateTime? dueAt,
  bool isCompleted = false,
  DateTime? deletedAt,
}) {
  final ts = DateTime.utc(2026, 12, 1, 10);
  return Task(
    id: id,
    title: title,
    dueAt: dueAt,
    allDay: false,
    isCompleted: isCompleted,
    syncState: SyncState.synced,
    createdAt: ts,
    updatedAt: ts,
    deletedAt: deletedAt,
  );
}

void main() {
  late FakeClock clock;
  late RecordingScheduler scheduler;
  late _MockTaskRepository taskRepo;

  setUp(() {
    clock = FakeClock(DateTime.utc(2026, 12, 10, 12, 0));
    scheduler = RecordingScheduler();
    taskRepo = _MockTaskRepository();
  });

  group('rescheduleTaskRemindersAfterBoot', () {
    test('schedules upcoming incomplete tasks and skips others', () async {
      final tasks = [
        _makeTask(
          id: 'upcoming',
          title: 'Buy milk',
          dueAt: DateTime.utc(2026, 12, 12, 15, 0),
        ),
        _makeTask(
          id: 'completed',
          title: 'Done task',
          dueAt: DateTime.utc(2026, 12, 12, 15, 0),
          isCompleted: true,
        ),
        _makeTask(
          id: 'deleted',
          title: 'Deleted task',
          dueAt: DateTime.utc(2026, 12, 12, 15, 0),
          deletedAt: DateTime.utc(2026, 12, 10, 8, 0),
        ),
        _makeTask(id: 'no-due', title: 'Someday task'),
        _makeTask(
          id: 'past',
          title: 'Old task',
          dueAt: DateTime.utc(2026, 12, 9, 10, 0),
        ),
      ];
      when(() => taskRepo.allTasksForSync()).thenAnswer((_) async => Ok(tasks));

      final result = await rescheduleTaskRemindersAfterBoot(
        scheduler: scheduler,
        taskRepository: taskRepo,
        clock: clock,
      );

      expect(result.isOk, isTrue);
      expect(scheduler.scheduled.map((n) => n.id), ['task_upcoming']);
      expect(scheduler.requestPermissionCalls, 0);
    });

    test('returns Ok(null) without prompting when permission denied', () async {
      scheduler.setPermission(PermissionState.denied);

      final result = await rescheduleTaskRemindersAfterBoot(
        scheduler: scheduler,
        taskRepository: taskRepo,
        clock: clock,
      );

      expect(result.isOk, isTrue);
      expect(scheduler.scheduled, isEmpty);
      expect(scheduler.requestPermissionCalls, 0);
      verifyNever(() => taskRepo.allTasksForSync());
    });

    test('propagates Err when allTasksForSync fails', () async {
      const failure = StorageFailure(detail: 'db error');
      when(() => taskRepo.allTasksForSync())
          .thenAnswer((_) async => const Err(failure));

      final result = await rescheduleTaskRemindersAfterBoot(
        scheduler: scheduler,
        taskRepository: taskRepo,
        clock: clock,
      );

      expect(result.isErr, isTrue);
      expect(result.failureOrNull, same(failure));
    });

    test('propagates Err when scheduler.schedule fails', () async {
      const failure = StorageFailure(detail: 'schedule error');
      final failingScheduler = _FailingScheduler(failure);
      when(() => taskRepo.allTasksForSync()).thenAnswer(
        (_) async => Ok([
          _makeTask(
            id: 'upcoming',
            title: 'Buy milk',
            dueAt: DateTime.utc(2026, 12, 12, 15, 0),
          ),
        ]),
      );

      final result = await rescheduleTaskRemindersAfterBoot(
        scheduler: failingScheduler,
        taskRepository: taskRepo,
        clock: clock,
      );

      expect(result.isErr, isTrue);
      expect(result.failureOrNull, same(failure));
    });
  });

  test('notificationSchedulerProvider registers all 3 reschedulers', () async {
    final plugin = _MockFlutterLocalNotificationsPlugin();
    final settings = _MockSettingsRepository();
    when(settings.isRetentionNotificationsEnabled)
        .thenAnswer((_) async => false);
    when(() => plugin.cancel(id: any(named: 'id'))).thenAnswer((_) async {});

    final container = ProviderContainer(
      overrides: [
        localNotificationsPluginProvider.overrideWithValue(plugin),
        settingsRepositoryProvider.overrideWithValue(settings),
        taskRepositoryProvider.overrideWithValue(taskRepo),
        billRepositoryProvider.overrideWithValue(_MockBillRepository()),
        billPaymentRepositoryProvider.overrideWithValue(
          _MockBillPaymentRepository(),
        ),
        clockProvider.overrideWithValue(clock),
      ],
    );
    addTearDown(container.dispose);

    final port = container.read(notificationSchedulerProvider);
    expect(port, isA<LocalNotificationScheduler>());
    expect((port as LocalNotificationScheduler).reschedulers, hasLength(3));
    expect((await port.rescheduleAllAfterBoot()).isOk, isTrue);
  });
}

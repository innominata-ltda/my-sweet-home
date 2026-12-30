import 'package:flutter_test/flutter_test.dart';
import 'package:googleapis/calendar/v3.dart' as calendar;
import 'package:my_sweet_home/core/id/id_generator.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/data/auth/google_auth_session_manager.dart';
import 'package:my_sweet_home/features/tasks/data/adapters/google_calendar_adapter.dart';
import 'package:my_sweet_home/features/tasks/domain/calendar_gateway_port.dart';
import 'package:my_sweet_home/features/tasks/domain/conflict_resolution_port.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart';
import 'package:my_sweet_home/features/tasks/domain/repositories.dart';
import 'package:my_sweet_home/features/tasks/domain/sync_executor.dart';
import 'package:my_sweet_home/features/tasks/domain/sync_reconciler.dart';

final class _FakeRepo implements TaskRepository {
  final Map<TaskId, Task> tasks = {};

  @override
  Future<Result<List<Task>, Failure>> allTasksForSync() async =>
      Ok(tasks.values.toList());

  @override
  Future<Result<Task, Failure>> saveSyncedTask(Task task) async {
    tasks[task.id] = task;
    return Ok(task);
  }

  @override
  Future<Result<void, Failure>> deleteLocalPermanently(TaskId id) async {
    tasks.remove(id);
    return const Ok(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _FakeGateway implements CalendarGatewayPort {
  bool failPush = false;

  @override
  Future<Result<RemoteEvent, CalendarFailure>> push(
    TaskEvent e, {
    bool interactive = true,
  }) async {
    if (failPush) return const Err(CalendarFailure('push failed'));
    return Ok(
      RemoteEvent(
        id: e.remoteEventId ?? 'ev-1',
        etag: 'etag-new',
        updatedAt: DateTime.utc(2026, 10, 15),
        summary: e.title,
        allDay: e.allDay,
        status: 'confirmed',
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _FixedConflictResolver implements ConflictResolutionPort {
  final ConflictChoice choice;
  const _FixedConflictResolver(this.choice);

  @override
  Future<Result<ConflictChoice, Failure>> resolve(Conflict c) async =>
      Ok(choice);
}

void main() {
  final now = DateTime.utc(2026, 10, 15, 12);

  test(
    'DefaultSyncReconciler preserves Trash, out-of-window, and conflict tasks',
    () {
      const reconciler = DefaultSyncReconciler();
      final trashNoRemote = Task(
        id: 't-trash',
        title: 'Trash',
        allDay: false,
        isCompleted: false,
        remoteEventId: 'r-trash',
        syncState: SyncState.synced,
        createdAt: now,
        updatedAt: now,
        deletedAt: now,
      );
      final outOfWindow = Task(
        id: 't-far',
        title: 'Far future',
        dueAt: now.add(const Duration(days: 200)),
        allDay: true,
        isCompleted: false,
        remoteEventId: 'r-far',
        syncState: SyncState.synced,
        createdAt: now,
        updatedAt: now,
      );
      final conflicted = Task(
        id: 't-conf',
        title: 'Conflicted',
        allDay: false,
        isCompleted: false,
        remoteEventId: 'r-conf',
        syncState: SyncState.conflict,
        createdAt: now,
        updatedAt: now,
      );

      final plan = reconciler.reconcile(
        local: [trashNoRemote, outOfWindow, conflicted],
        remote: RemoteSnapshot(events: const [], snapshotAt: now),
        lastSyncAt: null,
        window: DateTimeRange(
          start: now.subtract(const Duration(days: 30)),
          end: now.add(const Duration(days: 90)),
        ),
      );

      expect(plan.toPush, isEmpty);
      expect(plan.toDeleteLocal, isEmpty);
      expect(plan.unchanged.toSet(), {'t-trash', 't-far', 't-conf'});
    },
  );

  test(
    'DefaultSyncExecutor preserves conflict state and propagates errors',
    () async {
      final repo = _FakeRepo();
      final gateway = _FakeGateway()..failPush = true;
      final conflicted = Task(
        id: 't-conf',
        title: 'Conflicted',
        allDay: false,
        isCompleted: false,
        remoteEventId: 'r-conf',
        syncState: SyncState.conflict,
        createdAt: now,
        updatedAt: now,
      );
      repo.tasks[conflicted.id] = conflicted;

      final executor = DefaultSyncExecutor(
        gateway: gateway,
        repository: repo,
        idGenerator: const UuidV7Generator(),
        clock: const SystemClock(),
        conflictResolver: const _FixedConflictResolver(
          ConflictChoice.keepLocal,
        ),
      );

      final unchangedRes = await executor.apply(
        const SyncPlan(
          toPush: [],
          toPull: [],
          toDeleteLocal: [],
          conflicts: [],
          unchanged: ['t-conf'],
        ),
      );
      expect(unchangedRes.isOk, isTrue);
      expect(repo.tasks['t-conf']!.syncState, SyncState.conflict);

      final res = await executor.apply(
        SyncPlan(
          toPush: const [],
          toPull: const [],
          toDeleteLocal: const [],
          conflicts: [
            Conflict(
              conflicted,
              RemoteEvent(
                id: 'r-conf',
                etag: 'e2',
                updatedAt: now,
                allDay: false,
                status: 'confirmed',
              ),
            ),
          ],
          unchanged: const [],
        ),
      );
      expect(res.isErr, isTrue);
    },
  );

  test('GoogleCalendarAdapter close clears cached api cleanly', () {
    final adapter = GoogleCalendarAdapter(
      calendarApi: calendar.CalendarApi(
        GoogleBearerAuthClient(const {'Authorization': 'Bearer t'}),
      ),
    );
    expect(() => adapter.close(), returnsNormally);
  });
}

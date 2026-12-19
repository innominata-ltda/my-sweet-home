import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart';
import 'package:my_sweet_home/features/tasks/domain/task_reminder_planner.dart';

Task _buildTask({
  String id = 't1',
  String title = 'Pay rent',
  DateTime? dueAt,
  bool allDay = false,
  bool isCompleted = false,
  DateTime? deletedAt,
}) {
  final stamp = DateTime.utc(2026, 6, 1, 12, 0);
  return Task(
    id: id,
    title: title,
    dueAt: dueAt,
    allDay: allDay,
    isCompleted: isCompleted,
    deletedAt: deletedAt,
    syncState: SyncState.dirty,
    createdAt: stamp,
    updatedAt: stamp,
  );
}

void main() {
  const quiet = QuietHours();
  const planner = DefaultTaskReminderPlanner();

  group('QuietHours.adjust', () {
    test(
      'pushes evening quiet-hour time to next day pushToHour in local time',
      () {
        final input = DateTime(2026, 6, 15, 22, 15);
        final adjusted = quiet.adjust(input);

        expect(adjusted.isUtc, isFalse);
        expect(adjusted, DateTime(2026, 6, 16, 8, 15));
      },
    );

    test('pushes early-morning quiet-hour time to same day pushToHour in local time', () {
      final input = DateTime(2026, 6, 15, 6, 45);
      final adjusted = quiet.adjust(input);

      expect(adjusted.isUtc, isFalse);
      expect(adjusted, DateTime(2026, 6, 15, 8, 45));
    });

    test('keeps daytime time unchanged in local time', () {
      final input = DateTime(2026, 6, 15, 10, 30);
      final adjusted = quiet.adjust(input);

      expect(adjusted.isUtc, isFalse);
      expect(adjusted, input);
    });

    test(
      'evaluates UTC input in local wall-clock time and returns local DateTime',
      () {
        final localQuiet = DateTime(2026, 6, 15, 23, 20);
        final utcInput = localQuiet.toUtc();
        final adjusted = quiet.adjust(utcInput);

        expect(adjusted.isUtc, isFalse);
        expect(adjusted, DateTime(2026, 6, 16, 8, 20));
      },
    );
  });

  group('DefaultTaskReminderPlanner', () {
    test(
      'schedules timed task with UTC dueAt at matching local wall-clock time',
      () {
        final localDue = DateTime(2026, 6, 15, 14, 30);
        final task = _buildTask(dueAt: localDue.toUtc(), allDay: false);
        final now = DateTime(2026, 6, 15, 8, 0);

        final result = planner.plan(task: task, now: now, quiet: quiet);

        expect(result, hasLength(1));
        expect(result.first.id, 'task_t1');
        expect(result.first.payload, '/tarefas');
        expect(result.first.scheduledAt.isUtc, isFalse);
        expect(result.first.scheduledAt, localDue);
      },
    );

    test('adjusts timed task with UTC dueAt falling in local quiet hours', () {
      final localDue = DateTime(2026, 6, 15, 22, 5);
      final task = _buildTask(dueAt: localDue.toUtc(), allDay: false);
      final now = DateTime(2026, 6, 15, 8, 0);

      final result = planner.plan(task: task, now: now, quiet: quiet);

      expect(result, hasLength(1));
      expect(result.first.scheduledAt.isUtc, isFalse);
      expect(result.first.scheduledAt, DateTime(2026, 6, 16, 8, 5));
    });

    test('schedules all-day task at 09:00 local time', () {
      final task = _buildTask(dueAt: DateTime.utc(2026, 6, 15), allDay: true);
      final now = DateTime(2026, 6, 14, 18, 0);

      final result = planner.plan(task: task, now: now, quiet: quiet);

      expect(result, hasLength(1));
      expect(result.first.scheduledAt.isUtc, isFalse);
      expect(result.first.scheduledAt, DateTime(2026, 6, 15, 9, 0));
    });

    test(
      'returns empty list for completed, deleted, missing dueAt, or past task',
      () {
        final now = DateTime(2026, 6, 15, 12, 0);
        final futureUtc = DateTime(2026, 6, 16, 12, 0).toUtc();

        expect(
          planner.plan(
            task: _buildTask(dueAt: futureUtc, isCompleted: true),
            now: now,
            quiet: quiet,
          ),
          isEmpty,
        );
        expect(
          planner.plan(
            task: _buildTask(dueAt: futureUtc, deletedAt: now.toUtc()),
            now: now,
            quiet: quiet,
          ),
          isEmpty,
        );
        expect(
          planner.plan(task: _buildTask(dueAt: null), now: now, quiet: quiet),
          isEmpty,
        );
        expect(
          planner.plan(
            task: _buildTask(dueAt: DateTime(2026, 6, 15, 10, 0).toUtc()),
            now: now,
            quiet: quiet,
          ),
          isEmpty,
        );
      },
    );
  });
}

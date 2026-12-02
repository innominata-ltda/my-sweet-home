import 'package:my_sweet_home/core/home_widgets/home_widget_action_dispatcher.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/tasks/domain/models.dart';
import 'package:my_sweet_home/features/tasks/domain/repositories.dart';

Task buildTodayTask(
  String id,
  String title, {
  DateTime? due,
  DateTime? createdAt,
  bool done = false,
  DateTime? deletedAt,
  String? rule,
}) {
  final base = DateTime.utc(2026, 12, 1, 8);
  return Task(
    id: id,
    title: title,
    dueAt: due,
    allDay: false,
    isCompleted: done,
    recurringRuleId: rule,
    syncState: SyncState.synced,
    createdAt: createdAt ?? base,
    updatedAt: base,
    deletedAt: deletedAt,
  );
}

HomeWidgetAction buildCompleteTaskAction([String? id]) => HomeWidgetAction(
  domain: 'tasks',
  verb: 'complete',
  params: id == null ? const {} : {'id': id},
);

class FakeTodayTaskRepo implements TaskRepository {
  FakeTodayTaskRepo(this.tasks);

  final List<Task> tasks;
  final List<TaskId> calls = <TaskId>[];
  DateTimeRange? lastRange;
  Failure? inRangeErr;
  Failure? completeErr;
  bool throwComplete = false;

  @override
  Future<Result<List<Task>, Failure>> inRange(DateTimeRange range) async {
    lastRange = range;
    return inRangeErr != null ? Err(inRangeErr!) : Ok(List.unmodifiable(tasks));
  }

  @override
  Future<Result<Task, Failure>> complete(TaskId id) async {
    calls.add(id);
    if (throwComplete) throw StateError('vault locked');
    if (completeErr != null) return Err(completeErr!);
    final index = tasks.indexWhere((t) => t.id == id);
    if (index == -1) return Err(NotFoundFailure(what: 'Task $id'));
    final cur = tasks[index];
    if (cur.isCompleted) return Ok(cur);
    tasks[index] = cur.copyWith(isCompleted: true);
    if (cur.recurringRuleId != null &&
        !tasks.any((t) => t.id == '${id}_next')) {
      tasks.add(
        buildTodayTask(
          '${id}_next',
          cur.title,
          due: cur.createdAt.add(const Duration(days: 1)),
          rule: cur.recurringRuleId,
        ),
      );
    }
    return Ok(tasks[index]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

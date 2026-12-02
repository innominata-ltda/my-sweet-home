import 'package:my_sweet_home/core/home_widgets/home_widget_action_dispatcher.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/features/tasks/domain/repositories.dart';

/// Handles interactive `mshwidget://action/tasks/complete?id=...` callbacks.
class CompleteTaskWidgetAction {
  /// Creates an action handler that marks tasks completed via [taskRepository].
  const CompleteTaskWidgetAction({required this.taskRepository});

  /// Registered action domain.
  static const String domain = 'tasks';

  /// Registered action verb.
  static const String verb = 'complete';

  /// Repository used to mark tasks completed.
  final TaskRepository taskRepository;

  /// Registers this handler on [dispatcher] with post-action widget refresh.
  void registerOn(HomeWidgetActionDispatcher dispatcher) {
    dispatcher.register(
      domain,
      verb,
      call,
      refreshKind: HomeWidgetKind.todayTasks,
    );
  }

  /// Completes the target task idempotently, ignoring missing IDs and failures.
  Future<void> call(HomeWidgetAction action) async {
    final id = action.params['id']?.trim();
    if (id == null || id.isEmpty) {
      return;
    }

    try {
      final result = await taskRepository.complete(id);
      if (result.isErr) {
        // Ignore missing tasks or repository errors so double-taps stay safe.
        return;
      }
    } on Object {
      // Isolate unexpected database or vault errors in background callbacks.
      return;
    }
  }
}

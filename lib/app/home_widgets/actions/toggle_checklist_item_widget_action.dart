import 'package:my_sweet_home/core/home_widgets/home_widget_action_dispatcher.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/extras/domain/repositories/checklist_repository.dart';

/// Handles `mshwidget://action/checklist/toggle?id=...` widget taps.
///
/// Marks the target pending first-home checklist item as completed idempotently
/// so rapid repeated taps are safe.
class ToggleChecklistItemWidgetAction {
  /// Creates an action handler backed by [checklistRepository].
  ToggleChecklistItemWidgetAction({required this.checklistRepository});

  /// Action domain segment.
  static const String domain = 'checklist';

  /// Action verb segment.
  static const String verb = 'toggle';

  /// Repository queried and updated for first-home checklist items.
  final ChecklistRepository checklistRepository;

  /// Registers this handler on [dispatcher] with post-action widget refresh.
  void registerOn(HomeWidgetActionDispatcher dispatcher) {
    dispatcher.register(
      domain,
      verb,
      call,
      refreshKind: HomeWidgetKind.firstHomeChecklist,
    );
  }

  /// Marks the referenced checklist item if it exists and is still pending.
  Future<void> call(HomeWidgetAction action) async {
    final itemId = action.params['id']?.trim();
    if (itemId == null || itemId.isEmpty) {
      return;
    }

    final itemsResult = await checklistRepository.getItems();
    final items = switch (itemsResult) {
      Ok(:final value) => value,
      Err() => null,
    };
    if (items == null) {
      return;
    }

    for (final item in items) {
      if (item.id == itemId) {
        if (!item.isMarked) {
          await checklistRepository.toggleItemMarked(itemId);
        }
        return;
      }
    }
  }
}

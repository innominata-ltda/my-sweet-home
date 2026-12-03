import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/extras/domain/models/checklist_item.dart';
import 'package:my_sweet_home/features/extras/domain/repositories/checklist_repository.dart';

/// Builds the JSON payload for the First-Home Checklist home screen widget.
class FirstHomeChecklistSnapshotBuilder implements HomeWidgetSnapshotBuilder {
  /// Creates a snapshot builder backed by [checklistRepository].
  const FirstHomeChecklistSnapshotBuilder({required this.checklistRepository});

  /// Maximum number of pending items rendered directly in the widget layout.
  static const int maxVisiblePendingItems = 20;

  /// Repository queried for first-home checklist items.
  final ChecklistRepository checklistRepository;

  @override
  HomeWidgetKind get kind => HomeWidgetKind.firstHomeChecklist;

  @override
  Future<Map<String, Object?>?> buildPayload({
    required bool hideValues,
    required DateTime nowUtc,
  }) async {
    final Result<List<ChecklistItem>, Failure> result;
    try {
      result = await checklistRepository.getItems();
    } on Object {
      return null;
    }

    final List<ChecklistItem> items;
    switch (result) {
      case Ok(:final value):
        items = value;
      case Err():
        return null;
    }

    final totalCount = items.length;
    final completedCount = items.where((item) => item.isMarked).length;
    final percent = totalCount == 0
        ? 0
        : ((completedCount * 100) ~/ totalCount).clamp(0, 100);
    final isCompleted = totalCount > 0 && completedCount == totalCount;

    final pending =
        items.where((item) => !item.isMarked).toList(growable: false)
          ..sort(_comparePending);

    final visibleMaps = pending
        .take(maxVisiblePendingItems)
        .map(
          (item) => <String, Object?>{
            'id': item.id,
            'title': item.title,
            'roomCategory': item.roomCategory,
          },
        )
        .toList(growable: false);

    final pendingOverflowCount = pending.length > maxVisiblePendingItems
        ? pending.length - maxVisiblePendingItems
        : 0;

    return <String, Object?>{
      'totalCount': totalCount,
      'completedCount': completedCount,
      'percent': percent,
      'isCompleted': isCompleted,
      'pendingOverflowCount': pendingOverflowCount,
      'pendingItems': visibleMaps,
    };
  }

  static int _comparePending(ChecklistItem a, ChecklistItem b) {
    final positionComparison = a.position.compareTo(b.position);
    if (positionComparison != 0) {
      return positionComparison;
    }
    final titleComparison = a.title.toLowerCase().compareTo(
      b.title.toLowerCase(),
    );
    if (titleComparison != 0) {
      return titleComparison;
    }
    return a.id.compareTo(b.id);
  }
}

import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_list.dart';
import 'package:my_sweet_home/features/shopping/domain/repositories/shopping_list_repository.dart';

/// Builds the widget snapshot payload for [HomeWidgetKind.shoppingList].
///
/// Targets the `'default'` shopping list when present and active, falling back
/// to the first non-archived list. Publishes up to [maxVisibleItems] unchecked
/// items along with totals and overflow counts.
class ShoppingListSnapshotBuilder implements HomeWidgetSnapshotBuilder {
  /// Creates a builder reading shopping lists from [shoppingListRepository].
  ShoppingListSnapshotBuilder({required this.shoppingListRepository});

  /// Default shopping list ID prioritized by the home screen widget.
  static const String defaultListId = 'default';

  /// Maximum number of unchecked items included in the widget payload.
  static const int maxVisibleItems = 20;

  /// Repository queried for the active shopping list.
  final ShoppingListRepository shoppingListRepository;

  @override
  HomeWidgetKind get kind => HomeWidgetKind.shoppingList;

  @override
  Future<Map<String, Object?>?> buildPayload({
    required bool hideValues,
    required DateTime nowUtc,
  }) async {
    ShoppingList? activeList;
    final defaultResult = await shoppingListRepository.getById(defaultListId);
    if (defaultResult case Ok(:final value) when !value.isArchived) {
      activeList = value;
    } else {
      final allResult = await shoppingListRepository.getAll();
      switch (allResult) {
        case Err():
          return null;
        case Ok(:final value):
          for (final candidate in value) {
            if (!candidate.isArchived) {
              activeList = candidate;
              break;
            }
          }
      }
    }

    if (activeList == null) {
      return _emptyPayload();
    }

    final unchecked = activeList.items
        .where((item) => !item.isBought)
        .toList(growable: false);
    final visibleMaps = unchecked
        .take(maxVisibleItems)
        .map(
          (item) => <String, Object?>{
            'id': item.id,
            'name': item.parsedName.trim().isEmpty
                ? item.rawText
                : item.parsedName,
            'quantity': _formatQuantity(item.parsedQuantity),
          },
        )
        .toList(growable: false);
    final overflowCount = unchecked.length > maxVisibleItems
        ? unchecked.length - maxVisibleItems
        : 0;

    return <String, Object?>{
      'listId': activeList.id,
      'listName': activeList.name,
      'totalUnchecked': unchecked.length,
      'overflowCount': overflowCount,
      'items': visibleMaps,
    };
  }

  static Map<String, Object?> _emptyPayload() => <String, Object?>{
    'listId': defaultListId,
    'listName': '',
    'totalUnchecked': 0,
    'overflowCount': 0,
    'items': <Object>[],
  };

  static String _formatQuantity(Quantity? quantity) {
    if (quantity == null) {
      return '';
    }
    final valueMilli = quantity.valueMilli;
    final unitName = quantity.unit.name;
    if (valueMilli % 1000 == 0) {
      return '${valueMilli ~/ 1000} $unitName';
    }
    final formatted = quantity.displayValue
        .toStringAsFixed(3)
        .replaceFirst(RegExp(r'\.?0+$'), '');
    return '$formatted $unitName';
  }
}

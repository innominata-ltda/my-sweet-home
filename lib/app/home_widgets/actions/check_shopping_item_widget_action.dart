import 'package:my_sweet_home/core/home_widgets/home_widget_action_dispatcher.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/features/shopping/domain/repositories/shopping_list_repository.dart';

/// Handles `mshwidget://action/shopping/check?id=...&listId=...` widget taps.
///
/// Marks the target shopping item as bought using [Clock.nowUtc] and persists
/// the updated list idempotently so rapid repeated taps are safe.
class CheckShoppingItemWidgetAction {
  /// Creates an action handler backed by [shoppingListRepository] and [clock].
  CheckShoppingItemWidgetAction({
    required this.shoppingListRepository,
    required this.clock,
  });

  /// Action domain segment.
  static const String domain = 'shopping';

  /// Action verb segment.
  static const String verb = 'check';

  /// Default list ID used when the action URI omits `listId`.
  static const String defaultListId = 'default';

  /// Repository used to load and persist updated shopping lists.
  final ShoppingListRepository shoppingListRepository;

  /// Clock providing UTC timestamps for `boughtAt`.
  final Clock clock;

  /// Registers this handler on [dispatcher] with post-action widget refresh.
  void registerOn(HomeWidgetActionDispatcher dispatcher) {
    dispatcher.register(
      domain,
      verb,
      call,
      refreshKind: HomeWidgetKind.shoppingList,
    );
  }

  /// Marks the referenced shopping item as bought if it exists and is pending.
  Future<void> call(HomeWidgetAction action) async {
    final itemId = action.params['id']?.trim();
    if (itemId == null || itemId.isEmpty) {
      return;
    }

    final rawListId = action.params['listId']?.trim();
    final listId = (rawListId == null || rawListId.isEmpty)
        ? defaultListId
        : rawListId;

    final listResult = await shoppingListRepository.getById(listId);
    final list = switch (listResult) {
      Ok(:final value) => value,
      Err() => null,
    };
    if (list == null) {
      return;
    }

    final targetIndex = list.items.indexWhere((item) => item.id == itemId);
    if (targetIndex == -1) {
      return;
    }
    final target = list.items[targetIndex];
    if (target.isBought) {
      return;
    }

    final boughtAt = clock.nowUtc().toUtc();
    final updatedItems = [
      for (var i = 0; i < list.items.length; i++)
        i == targetIndex ? target.copyWith(boughtAt: boughtAt) : list.items[i],
    ];
    await shoppingListRepository.save(list.copyWith(items: updatedItems));
  }
}

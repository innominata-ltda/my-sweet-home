import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/home_widgets/actions/check_shopping_item_widget_action.dart';
import 'package:my_sweet_home/app/home_widgets/actions/complete_task_widget_action.dart';
import 'package:my_sweet_home/app/home_widgets/actions/toggle_checklist_item_widget_action.dart';
import 'package:my_sweet_home/app/home_widgets/builders/due_bills_snapshot_builder.dart';
import 'package:my_sweet_home/app/home_widgets/builders/economy_goal_snapshot_builder.dart';
import 'package:my_sweet_home/app/home_widgets/builders/favorite_recipes_snapshot_builder.dart';
import 'package:my_sweet_home/app/home_widgets/builders/first_home_checklist_snapshot_builder.dart';
import 'package:my_sweet_home/app/home_widgets/builders/mascot_snapshot_builder.dart';
import 'package:my_sweet_home/app/home_widgets/builders/month_balance_snapshot_builder.dart';
import 'package:my_sweet_home/app/home_widgets/builders/shopping_list_snapshot_builder.dart';
import 'package:my_sweet_home/app/home_widgets/builders/stock_alert_snapshot_builder.dart';
import 'package:my_sweet_home/app/home_widgets/builders/today_tasks_snapshot_builder.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_action_dispatcher.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/features/bills/data/bills_repository_provider.dart';
import 'package:my_sweet_home/features/expenses/data/expense_providers.dart';
import 'package:my_sweet_home/features/extras/data/checklist_repository_provider.dart';
import 'package:my_sweet_home/features/extras/data/savings_goal_repository_provider.dart';
import 'package:my_sweet_home/features/extras/data/stock_repository_provider.dart';
import 'package:my_sweet_home/features/mascot/data/mascot_repository_provider.dart';
import 'package:my_sweet_home/features/products/data/product_repository_provider.dart';
import 'package:my_sweet_home/features/recipes/data/recipe_repository_provider.dart';
import 'package:my_sweet_home/features/shopping/data/shopping_repository_provider.dart';
import 'package:my_sweet_home/features/tasks/data/task_repository_provider.dart';

/// Builds the list of [HomeWidgetSnapshotBuilder] instances wired to feature
/// repositories via Riverpod [ref].
List<HomeWidgetSnapshotBuilder> buildAppHomeWidgetSnapshotBuilders(
  Ref ref,
) => <HomeWidgetSnapshotBuilder>[
  MonthBalanceSnapshotBuilder(
    monthSummaryRepository: ref.watch(monthSummaryRepositoryProvider),
  ),
  DueBillsSnapshotBuilder(
    billRepository: ref.watch(billRepositoryProvider),
    paymentRepository: ref.watch(billPaymentRepositoryProvider),
  ),
  TodayTasksSnapshotBuilder(taskRepository: ref.watch(taskRepositoryProvider)),
  ShoppingListSnapshotBuilder(
    shoppingListRepository: ref.watch(shoppingListRepositoryProvider),
  ),
  MascotSnapshotBuilder(
    mascotRepository: ref.watch(mascotRepositoryProvider),
    monthSummaryRepository: ref.watch(monthSummaryRepositoryProvider),
    billRepository: ref.watch(billRepositoryProvider),
    billPaymentRepository: ref.watch(billPaymentRepositoryProvider),
    taskRepository: ref.watch(taskRepositoryProvider),
  ),
  StockAlertSnapshotBuilder(
    stockRepository: ref.watch(stockRepositoryProvider),
    productRepository: ref.watch(productRepositoryProvider),
  ),
  EconomyGoalSnapshotBuilder(
    savingsGoalRepository: ref.watch(savingsGoalRepositoryProvider),
    monthSummaryRepository: ref.watch(monthSummaryRepositoryProvider),
  ),
  FavoriteRecipesSnapshotBuilder(
    recipeRepository: ref.watch(recipeRepositoryProvider),
  ),
  FirstHomeChecklistSnapshotBuilder(
    checklistRepository: ref.watch(checklistRepositoryProvider),
  ),
];

/// Builds and configures the interactive home widget action dispatcher.
HomeWidgetActionDispatcher buildAppHomeWidgetActionDispatcher(Ref ref) {
  final dispatcher = HomeWidgetActionDispatcher(
    onRefreshWidget: (kind) =>
        ref.read(homeWidgetSyncCoordinatorProvider).syncKind(kind),
  );
  CompleteTaskWidgetAction(taskRepository: ref.watch(taskRepositoryProvider))
      .registerOn(dispatcher);
  CheckShoppingItemWidgetAction(
    shoppingListRepository: ref.watch(shoppingListRepositoryProvider),
    clock: ref.watch(clockProvider),
  ).registerOn(dispatcher);
  ToggleChecklistItemWidgetAction(
    checklistRepository: ref.watch(checklistRepositoryProvider),
  ).registerOn(dispatcher);
  return dispatcher;
}

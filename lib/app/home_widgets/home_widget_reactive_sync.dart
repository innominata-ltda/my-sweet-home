import 'dart:async';

import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/data/database/database.dart';

/// Observes database table mutations and schedules debounced per-kind widget
/// snapshot refreshes via [HomeWidgetSyncCoordinator].
class HomeWidgetReactiveSync {
  /// Creates a reactive sync observer listening to [tableUpdates] and
  /// invoking `coordinator.syncKind` after [debounceDuration] per affected
  /// [HomeWidgetKind].
  HomeWidgetReactiveSync({
    required HomeWidgetSyncCoordinator coordinator,
    required Stream<Set<String>> tableUpdates,
    Duration debounceDuration = defaultDebounceDuration,
    bool skipInitial = false,
  }) : _coordinator = coordinator,
       _debounceDuration = debounceDuration {
    final effectiveStream = skipInitial ? tableUpdates.skip(1) : tableUpdates;
    _subscription = effectiveStream.listen(
      _onTablesUpdated,
      onError: (Object _, StackTrace _) {
        // Keep stream errors isolated so widget reactive sync continues.
      },
      cancelOnError: false,
    );
  }

  /// Creates a reactive sync observer wired to Drift [database.tableUpdates].
  factory HomeWidgetReactiveSync.fromDatabase({
    required HomeWidgetSyncCoordinator coordinator,
    required AppDatabase database,
    Duration debounceDuration = defaultDebounceDuration,
  }) {
    return HomeWidgetReactiveSync(
      coordinator: coordinator,
      tableUpdates: database.tableUpdates().map(
        (updates) => updates.map((update) => update.table).toSet(),
      ),
      debounceDuration: debounceDuration,
    );
  }

  /// Default debounce window used to coalesce rapid in-app edits.
  static const Duration defaultDebounceDuration = Duration(milliseconds: 200);

  /// Maps Drift table names to all [HomeWidgetKind]s whose snapshots read them.
  static const Map<String, Set<HomeWidgetKind>> tableToWidgetKinds =
      <String, Set<HomeWidgetKind>>{
        'expenses': <HomeWidgetKind>{
          HomeWidgetKind.monthBalance,
          HomeWidgetKind.mascotMomo,
          HomeWidgetKind.economyGoal,
        },
        'budgets': <HomeWidgetKind>{
          HomeWidgetKind.monthBalance,
          HomeWidgetKind.mascotMomo,
          HomeWidgetKind.economyGoal,
        },
        'bills': <HomeWidgetKind>{
          HomeWidgetKind.dueBills,
          HomeWidgetKind.mascotMomo,
        },
        'bill_payments': <HomeWidgetKind>{
          HomeWidgetKind.dueBills,
          HomeWidgetKind.mascotMomo,
        },
        'tasks': <HomeWidgetKind>{
          HomeWidgetKind.todayTasks,
          HomeWidgetKind.mascotMomo,
        },
        'shopping_lists': <HomeWidgetKind>{HomeWidgetKind.shoppingList},
        'shopping_items': <HomeWidgetKind>{HomeWidgetKind.shoppingList},
        'stock_items': <HomeWidgetKind>{HomeWidgetKind.stockAlert},
        'products': <HomeWidgetKind>{HomeWidgetKind.stockAlert},
        'recipes': <HomeWidgetKind>{HomeWidgetKind.favoriteRecipes},
        'recipe_ingredients': <HomeWidgetKind>{HomeWidgetKind.favoriteRecipes},
        'recipe_tags': <HomeWidgetKind>{HomeWidgetKind.favoriteRecipes},
        'checklist_items': <HomeWidgetKind>{HomeWidgetKind.firstHomeChecklist},
        'settings': <HomeWidgetKind>{
          HomeWidgetKind.monthBalance,
          HomeWidgetKind.dueBills,
          HomeWidgetKind.shoppingList,
          HomeWidgetKind.mascotMomo,
          HomeWidgetKind.economyGoal,
        },
      };

  final HomeWidgetSyncCoordinator _coordinator;
  final Duration _debounceDuration;
  final Map<HomeWidgetKind, Timer> _pendingTimers = <HomeWidgetKind, Timer>{};
  late final StreamSubscription<Set<String>> _subscription;
  bool _disposed = false;

  void _onTablesUpdated(Set<String> tables) {
    if (_disposed || tables.isEmpty) return;
    final affectedKinds = <HomeWidgetKind>{};
    for (final table in tables) {
      final kinds = tableToWidgetKinds[table];
      if (kinds != null) {
        affectedKinds.addAll(kinds);
      }
    }
    for (final kind in affectedKinds) {
      _scheduleKindSync(kind);
    }
  }

  void _scheduleKindSync(HomeWidgetKind kind) {
    _pendingTimers[kind]?.cancel();
    _pendingTimers[kind] = Timer(_debounceDuration, () {
      _pendingTimers.remove(kind);
      if (_disposed) return;
      unawaited(_coordinator.syncKind(kind));
    });
  }

  /// Cancels pending debounce timers and the underlying table update stream.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    for (final timer in _pendingTimers.values) {
      timer.cancel();
    }
    _pendingTimers.clear();
    await _subscription.cancel();
  }
}

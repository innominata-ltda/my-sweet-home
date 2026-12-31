import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/app/motion/reduced_motion.dart';
import 'package:my_sweet_home/app/widgets/quick_action_fab.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';

class MainShellPage extends StatefulWidget {
  const MainShellPage({super.key, required this.child});

  final Widget child;

  @override
  State<MainShellPage> createState() => _MainShellPageState();
}

class _MainShellPageState extends State<MainShellPage> {
  double _dragDistance = 0.0;
  double _overscrollAccumulated = 0.0;
  bool _childScrolledHorizontally = false;
  bool _startedAtMin = false;
  bool _startedAtMax = false;
  bool _quickActionsOpen = false;

  static const double _swipeThreshold = 40.0;
  static const double _velocityThreshold = 200.0;

  int _calculateSelectedIndex(BuildContext context) {
    final location = GoRouterState.of(context).uri.toString();
    if (location == '/') {
      return 0;
    }
    if (location.startsWith('/listas') || location.startsWith('/compras')) {
      return 1;
    }
    if (location.startsWith('/tarefas') || location.startsWith('/calendario')) {
      return 2;
    }
    if (location.startsWith('/contas')) {
      return 3;
    }
    if (location.startsWith('/despesas') || location.startsWith('/orcamento')) {
      return 4;
    }
    return 0;
  }

  bool _isAtTabRoot(int index, String location) {
    final path = Uri.parse(location).path;
    return switch (index) {
      0 => path == '/',
      1 => path == '/compras' || path == '/listas',
      2 => path == '/tarefas',
      3 => path == '/contas',
      4 => path == '/despesas',
      _ => true,
    };
  }

  void _navigateToIndex(int index, BuildContext context) {
    if (index < 0 || index > 4) return;

    final currentIndex = _calculateSelectedIndex(context);
    final currentLocation = GoRouterState.of(context).uri.toString();
    if (currentIndex == index && _isAtTabRoot(index, currentLocation)) return;

    _dragDistance = 0.0;
    _overscrollAccumulated = 0.0;
    _childScrolledHorizontally = false;
    _startedAtMin = false;
    _startedAtMax = false;
    _quickActionsOpen = false;

    switch (index) {
      case 0:
        context.go('/');
        break;
      case 1:
        final current = GoRouterState.of(context).uri.toString();
        if (current.startsWith('/compras')) {
          context.go('/compras');
        } else if (_hasRoute(context, '/listas')) {
          context.go('/listas');
        } else {
          context.go('/compras');
        }
        break;
      case 2:
        context.go('/tarefas');
        break;
      case 3:
        context.go('/contas');
        break;
      case 4:
        context.go('/despesas');
        break;
    }
  }

  bool _hasRoute(BuildContext context, String path) {
    try {
      final routes = GoRouter.of(context).configuration.routes;
      return _containsPath(routes, path);
    } catch (_) {
      return false;
    }
  }

  bool _containsPath(List<RouteBase> routes, String path) {
    for (final route in routes) {
      if (route is GoRoute &&
          (route.path == path || route.path == path.replaceFirst('/', ''))) {
        return true;
      }
      if (route is ShellRoute) {
        if (_containsPath(route.routes, path)) return true;
      }
    }
    return false;
  }

  void _onSwipeLeft(BuildContext context) {
    final current = _calculateSelectedIndex(context);
    if (current < 4) {
      _navigateToIndex(current + 1, context);
    }
  }

  void _onSwipeRight(BuildContext context) {
    final current = _calculateSelectedIndex(context);
    if (current > 0) {
      _navigateToIndex(current - 1, context);
    }
  }

  Widget _wrapBodyWithScrim(
    BuildContext context,
    int selectedIndex,
    Widget body,
  ) {
    if (!_quickActionsOpen || selectedIndex != 0) return body;
    return Stack(
      children: [
        body,
        Positioned.fill(
          child: GestureDetector(
            key: const Key('home_quick_action_scrim'),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _quickActionsOpen = false),
            child: ColoredBox(
              color: Theme.of(context).colorScheme.scrim
                  .withValues(alpha: 0.32),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActionFab(BuildContext context, AppLocalizations l10n) {
    bool visualEffectsEnabled = true;
    try {
      final container = ProviderScope.containerOf(context, listen: false);
      visualEffectsEnabled = container.read(visualEffectsEnabledProvider);
    } catch (_) {
      visualEffectsEnabled = true;
    }
    final disableAnimations = shouldReduceMotion(
      context,
      visualEffectsEnabled: visualEffectsEnabled,
    );
    return QuickActionFab(
      isOpen: _quickActionsOpen,
      disableAnimations: disableAnimations,
      tooltip: l10n.quickActionOpen,
      closeTooltip: l10n.quickActionClose,
      onToggle: () => setState(() => _quickActionsOpen = !_quickActionsOpen),
      onClose: () => setState(() => _quickActionsOpen = false),
      actions: [
        QuickActionItem(
          itemKey: const Key('quick_action_new_expense'),
          icon: AppIcons.expense,
          label: l10n.quickActionNewExpense,
          onPressed: () => context.push('/despesas/nova'),
        ),
        QuickActionItem(
          itemKey: const Key('quick_action_shopping_list'),
          icon: AppIcons.shopping,
          label: l10n.quickActionShoppingList,
          onPressed: () => context.go('/listas'),
        ),
        QuickActionItem(
          itemKey: const Key('quick_action_new_task'),
          icon: AppIcons.task,
          label: l10n.quickActionNewTask,
          onPressed: () => context.go('/tarefas'),
        ),
        QuickActionItem(
          itemKey: const Key('quick_action_scan_receipt'),
          icon: AppIcons.camera,
          label: l10n.navScanReceipt,
          onPressed: () => context.push('/ocr'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selectedIndex = _calculateSelectedIndex(context);

    final scaffold = Scaffold(
      body: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification.metrics.axis != Axis.horizontal) {
            return false;
          }

          if (notification is ScrollStartNotification) {
            _childScrolledHorizontally = true;
            _overscrollAccumulated = 0.0;
            _startedAtMin = notification.metrics.extentBefore <= 0;
            _startedAtMax = notification.metrics.extentAfter <= 0;
          } else if (notification is OverscrollNotification) {
            if (_startedAtMin && notification.overscroll < 0) {
              _overscrollAccumulated += notification.overscroll;
            } else if (_startedAtMax && notification.overscroll > 0) {
              _overscrollAccumulated += notification.overscroll;
            }
          } else if (notification is ScrollUpdateNotification) {
            if (_startedAtMin &&
                notification.metrics.extentBefore <= 0 &&
                (notification.scrollDelta ?? 0) < 0) {
              _overscrollAccumulated += notification.scrollDelta!;
            } else if (_startedAtMax &&
                notification.metrics.extentAfter <= 0 &&
                (notification.scrollDelta ?? 0) > 0) {
              _overscrollAccumulated += notification.scrollDelta!;
            }
          } else if (notification is ScrollEndNotification) {
            if (_startedAtMin && _overscrollAccumulated <= -_swipeThreshold) {
              _onSwipeRight(context);
            } else if (_startedAtMax &&
                _overscrollAccumulated >= _swipeThreshold) {
              _onSwipeLeft(context);
            }
            _overscrollAccumulated = 0.0;
            _childScrolledHorizontally = false;
            _startedAtMin = false;
            _startedAtMax = false;
          }
          return false;
        },
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragUpdate: (details) {
            if (!_childScrolledHorizontally) {
              _dragDistance += details.primaryDelta ?? 0.0;
            }
          },
          onHorizontalDragEnd: (details) {
            if (_childScrolledHorizontally) {
              _dragDistance = 0.0;
              _childScrolledHorizontally = false;
              return;
            }
            final velocity = details.primaryVelocity ?? 0.0;
            if (_dragDistance <= -_swipeThreshold ||
                velocity <= -_velocityThreshold) {
              _onSwipeLeft(context);
            } else if (_dragDistance >= _swipeThreshold ||
                velocity >= _velocityThreshold) {
              _onSwipeRight(context);
            }
            _dragDistance = 0.0;
          },
          onHorizontalDragCancel: () {
            _dragDistance = 0.0;
            _childScrolledHorizontally = false;
          },
          child: _wrapBodyWithScrim(context, selectedIndex, widget.child),
        ),
      ),
      floatingActionButton: selectedIndex == 0
          ? _buildQuickActionFab(context, l10n)
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) => _navigateToIndex(index, context),
        destinations: [
          NavigationDestination(
            icon: const Icon(AppIcons.home),
            label: l10n.navHome,
          ),
          NavigationDestination(
            icon: const Icon(AppIcons.shopping),
            label: l10n.navShopping,
          ),
          NavigationDestination(
            icon: const Icon(AppIcons.tasks),
            label: l10n.navTasks,
          ),
          NavigationDestination(
            icon: const Icon(AppIcons.bill),
            label: l10n.navBills,
          ),
          NavigationDestination(
            icon: const Icon(AppIcons.budget),
            label: l10n.navExpenses,
          ),
        ],
      ),
    );
    return PopScope(
      canPop: !_quickActionsOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _quickActionsOpen) {
          setState(() => _quickActionsOpen = false);
        }
      },
      child: scaffold,
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/home_widgets/adapters/home_widget_adapter.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_action_dispatcher.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_port.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/core/settings/settings_providers.dart';

/// Platform adapter backing native OS home screen widget storage and updates.
final homeWidgetPortProvider = Provider<HomeWidgetPort>(
  (ref) => HomeWidgetAdapter(),
);

/// Dispatcher routing `mshwidget://action/...` callbacks to registered handlers.
final homeWidgetActionDispatcherProvider = Provider<HomeWidgetActionDispatcher>(
  (ref) => HomeWidgetActionDispatcher(),
);

/// Snapshot builders registered by feature modules for widget synchronization.
final homeWidgetSnapshotBuildersProvider =
    Provider<List<HomeWidgetSnapshotBuilder>>(
      (ref) => const <HomeWidgetSnapshotBuilder>[],
    );

/// Coordinator synchronizing widget snapshots with privacy masking support.
final homeWidgetSyncCoordinatorProvider = Provider<HomeWidgetSyncCoordinator>((
  ref,
) {
  return HomeWidgetSyncCoordinator(
    widgetPort: ref.watch(homeWidgetPortProvider),
    settingsRepository: ref.watch(settingsRepositoryProvider),
    clock: ref.watch(clockProvider),
    builders: ref.watch(homeWidgetSnapshotBuildersProvider),
  );
});

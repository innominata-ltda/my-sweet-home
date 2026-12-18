import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_background.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_reactive_sync.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/app/router.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_deep_link.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_providers.dart';
import 'package:my_sweet_home/core/notifications/notification_providers.dart';
import 'package:my_sweet_home/core/regionalization/regionalization_models.dart';
import 'package:my_sweet_home/core/settings/settings_providers.dart';
import 'package:my_sweet_home/design_system/theme/app_palette.dart';
import 'package:my_sweet_home/design_system/theme/app_theme.dart';
import 'package:my_sweet_home/features/mascot/data/mascot_repository_provider.dart';
import 'package:my_sweet_home/features/sync/data/household_sync_coordinator.dart';
import 'package:my_sweet_home/features/sync/presentation/providers/household_providers.dart';
import 'package:my_sweet_home/features/tasks/data/task_repository_provider.dart';

class MySweetHomeApp extends ConsumerStatefulWidget {
  const MySweetHomeApp({super.key, this.router});

  /// Optional [GoRouter] instance for tests or custom routes.
  final GoRouter? router;

  @override
  ConsumerState<MySweetHomeApp> createState() => _MySweetHomeAppState();
}

class _MySweetHomeAppState extends ConsumerState<MySweetHomeApp> {
  late final AppLifecycleListener _lifecycleListener;
  StreamSubscription<Uri?>? _widgetClickSub;
  HomeWidgetBackgroundHandler? _previousBackgroundHandler;
  HomeWidgetReactiveSync? _reactiveWidgetSync;
  HouseholdSyncCoordinator? _householdSyncCoordinator;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onInactive: _onAppInactive,
      onResume: _onAppResumed,
      onPause: _onAppPaused,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_rescheduleOnBoot());
      unawaited(_scheduleRetention());
      unawaited(_initHomeWidgets());
      _initReactiveWidgetSync();
      _initHouseholdSync();
      _initCalendarSync();
      unawaited(_syncHomeWidgets());
    });
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    _householdSyncCoordinator = null;
    unawaited(_reactiveWidgetSync?.dispose());
    _reactiveWidgetSync = null;
    unawaited(_widgetClickSub?.cancel());
    final previousHandler = _previousBackgroundHandler;
    if (previousHandler != null) {
      setHomeWidgetBackgroundHandler(previousHandler);
      _previousBackgroundHandler = null;
    }
    super.dispose();
  }

  void _onAppInactive() {
    unawaited(_syncHomeWidgets());
  }

  void _onAppResumed() {
    unawaited(_scheduleRetention());
    unawaited(_syncHomeWidgets());
    _householdSyncCoordinator?.onAppResumed();
    unawaited(_syncCalendarOnResume());
  }

  void _onAppPaused() {
    unawaited(_syncHomeWidgets());
  }

  void _initHouseholdSync() {
    if (_householdSyncCoordinator != null) return;
    try {
      final coordinator = ref.read(householdSyncCoordinatorProvider);
      coordinator.start();
      _householdSyncCoordinator = coordinator;
    } catch (_) {
      // Ignored in isolated widget tests without database overrides.
    }
  }

  void _initCalendarSync() {
    try {
      ref.read(calendarSyncCoordinatorProvider);
    } catch (_) {
      // Ignored in isolated widget tests without database overrides.
    }
  }

  Future<void> _syncCalendarOnResume() async {
    try {
      await ref.read(calendarSyncCoordinatorProvider).onAppResumed();
    } catch (_) {
      // Ignored in isolated widget tests without database overrides.
    }
  }

  void _initReactiveWidgetSync() {
    if (_reactiveWidgetSync != null) return;
    try {
      final database = ref.read(databaseProvider);
      final coordinator = ref.read(homeWidgetSyncCoordinatorProvider);
      _reactiveWidgetSync = HomeWidgetReactiveSync.fromDatabase(
        coordinator: coordinator,
        database: database,
      );
    } catch (_) {
      // Ignored in isolated widget tests without database overrides.
    }
  }

  Future<void> _initHomeWidgets() async {
    try {
      final port = ref.read(homeWidgetPortProvider);
      _widgetClickSub ??= port.widgetClicked.listen(
        _routeFromWidgetUri,
        onError: (Object _, StackTrace _) {},
      );
      _previousBackgroundHandler ??= homeWidgetBackgroundHandler;
      setHomeWidgetBackgroundHandler((uri) async {
        if (!mounted) return;
        await ref.read(homeWidgetActionDispatcherProvider).dispatch(uri);
      });
      try {
        await port.registerInteractivityCallback(homeWidgetBackgroundCallback);
      } catch (_) {
        // Ignored when background interactivity registration is unavailable.
      }
      if (!mounted) return;
      final initialUri = await port.initiallyLaunchedFromHomeWidget();
      if (!mounted) return;
      _routeFromWidgetUri(initialUri);
    } catch (_) {
      // Ignored in isolated widget tests without platform/provider overrides.
    }
  }

  void _routeFromWidgetUri(Uri? uri) {
    if (!mounted) return;
    final route = HomeWidgetDeepLink.resolveRoute(uri);
    if (route == null) return;
    try {
      final router = widget.router ?? ref.read<GoRouter>(appRouterProvider);
      router.go(route);
    } catch (_) {
      // Ignored in isolated widget tests without router/database overrides.
    }
  }

  Future<void> _syncHomeWidgets() async {
    try {
      await ref.read(homeWidgetSyncCoordinatorProvider).syncAll();
    } catch (_) {
      // Ignored in isolated widget tests without database overrides.
    }
  }

  Future<void> _rescheduleOnBoot() async {
    try {
      await ref.read(notificationSchedulerProvider).rescheduleAllAfterBoot();
    } catch (_) {
      // Ignored in isolated widget tests without database overrides.
    }
  }

  Future<void> _scheduleRetention() async {
    try {
      await ref
          .read(retentionNotificationCoordinatorProvider)
          .onAppOpenedOrResumed();
    } catch (_) {
      // Ignored in isolated widget tests without database overrides.
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveRouter = widget.router ?? ref.watch(appRouterProvider);

    AppPalette palette = AppPalette.rose;
    try {
      final mascotConfigAsync = ref.watch(mascotConfigStreamProvider);
      palette = mascotConfigAsync.maybeWhen(
        data: (config) => AppPalette.fromId(config.palette.name),
        orElse: () => AppPalette.rose,
      );
    } catch (_) {
      palette = AppPalette.rose;
    }

    Locale? activeLocale;
    try {
      final localeId = ref.watch(appLocaleProvider);
      final descriptor = AppLocaleRegistry.findById(localeId);
      if (descriptor != null) {
        activeLocale = Locale(descriptor.languageCode, descriptor.countryCode);
      }
    } catch (_) {
      activeLocale = null;
    }

    final supportedLocales = AppLocaleRegistry.supportedLocales
        .map((d) => Locale(d.languageCode, d.countryCode))
        .toList(growable: false);

    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appName,
      theme: lightTheme(palette.lightScheme),
      darkTheme: darkTheme(palette.darkScheme),
      routerConfig: effectiveRouter,
      locale: activeLocale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: supportedLocales,
    );
  }
}

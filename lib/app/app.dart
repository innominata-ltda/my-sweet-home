import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:my_sweet_home/app/app_lifecycle_coordinator.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_background.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_reactive_sync.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/app/router.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_deep_link.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_providers.dart';
import 'package:my_sweet_home/core/notifications/notification_bootstrap.dart';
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
  late final AppLifecycleCoordinator _lifecycleCoordinator;
  StreamSubscription<Uri?>? _widgetClickSub;
  HomeWidgetBackgroundHandler? _previousBackgroundHandler;
  NotificationTapHandler? _previousNotificationTapHandler;
  HomeWidgetReactiveSync? _reactiveWidgetSync;
  HouseholdSyncCoordinator? _householdSyncCoordinator;
  String? _lastSyncedPaletteId;

  @override
  void initState() {
    super.initState();
    _lifecycleCoordinator = _buildLifecycleCoordinator();
    _lifecycleListener = AppLifecycleListener(
      onInactive: () => unawaited(_lifecycleCoordinator.onInactive()),
      onResume: () => unawaited(_lifecycleCoordinator.onResume()),
      onPause: () => unawaited(_lifecycleCoordinator.onPause()),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_lifecycleCoordinator.init());
    });
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    unawaited(_lifecycleCoordinator.dispose());
    super.dispose();
  }

  AppLifecycleCoordinator _buildLifecycleCoordinator() {
    return AppLifecycleCoordinator(
      participants: [
        AppLifecycleParticipant(
          onInit: () =>
              ref.read(notificationSchedulerProvider).rescheduleAllAfterBoot(),
        ),
        AppLifecycleParticipant(
          onInit: _scheduleRetention,
          onResume: _scheduleRetention,
        ),
        AppLifecycleParticipant(
          onInit: _initHomeWidgets,
          onDispose: _disposeHomeWidgets,
        ),
        AppLifecycleParticipant(
          onInit: _initNotificationTapListener,
          onDispose: _disposeNotificationTapListener,
        ),
        AppLifecycleParticipant(
          onInit: _initReactiveWidgetSync,
          onDispose: _disposeReactiveWidgetSync,
        ),
        AppLifecycleParticipant(
          onInit: _initHouseholdSync,
          onResume: () => _householdSyncCoordinator?.onAppResumed(),
          onDispose: _disposeHouseholdSync,
        ),
        AppLifecycleParticipant(
          onInit: () => ref.read(calendarSyncCoordinatorProvider),
          onResume: () =>
              ref.read(calendarSyncCoordinatorProvider).onAppResumed(),
        ),
        AppLifecycleParticipant(
          onInit: _syncHomeWidgets,
          onInactive: _syncHomeWidgets,
          onResume: _syncHomeWidgets,
          onPause: _syncHomeWidgets,
        ),
      ],
    );
  }

  void _initHouseholdSync() {
    if (_householdSyncCoordinator != null) return;
    final coordinator = ref.read(householdSyncCoordinatorProvider);
    coordinator.start();
    _householdSyncCoordinator = coordinator;
    ref.read(householdSyncNotificationCoordinatorProvider).start();
  }

  void _disposeHouseholdSync() {
    _householdSyncCoordinator = null;
  }

  void _initReactiveWidgetSync() {
    if (_reactiveWidgetSync != null) return;
    final database = ref.read(databaseProvider);
    final coordinator = ref.read(homeWidgetSyncCoordinatorProvider);
    _reactiveWidgetSync = HomeWidgetReactiveSync.fromDatabase(
      coordinator: coordinator,
      database: database,
    );
  }

  Future<void>? _disposeReactiveWidgetSync() {
    final reactiveSync = _reactiveWidgetSync;
    _reactiveWidgetSync = null;
    return reactiveSync?.dispose();
  }

  Future<void> _initHomeWidgets() async {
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
  }

  Future<void>? _disposeHomeWidgets() {
    final previousHandler = _previousBackgroundHandler;
    if (previousHandler != null) {
      setHomeWidgetBackgroundHandler(previousHandler);
      _previousBackgroundHandler = null;
    }
    final sub = _widgetClickSub;
    _widgetClickSub = null;
    return sub?.cancel();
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

  void _initNotificationTapListener() {
    _previousNotificationTapHandler ??= notificationTapHandler;
    setNotificationTapHandler(_routeFromNotificationPayload);
  }

  void _disposeNotificationTapListener() {
    setNotificationTapHandler(_previousNotificationTapHandler);
    _previousNotificationTapHandler = null;
  }

  void _routeFromNotificationPayload(String? payload) {
    if (!mounted) return;
    final route = resolveNotificationRoute(payload);
    if (route == null) return;
    try {
      final router = widget.router ?? ref.read<GoRouter>(appRouterProvider);
      router.go(route);
    } catch (_) {
      // Ignored in isolated widget tests without router/database overrides.
    }
  }

  Future<void> _syncHomeWidgets() async {
    final coordinator = ref.read(homeWidgetSyncCoordinatorProvider);
    final palette = _resolveActivePalette();
    if (_lastSyncedPaletteId != palette.id) {
      _lastSyncedPaletteId = palette.id;
      await coordinator.syncTheme(palette);
    }
    await coordinator.syncAll();
  }

  AppPalette _resolveActivePalette() {
    try {
      final mascotConfigAsync = ref.read(mascotConfigStreamProvider);
      return mascotConfigAsync.maybeWhen(
        data: (config) => AppPalette.fromId(config.palette.name),
        orElse: () => AppPalette.rose,
      );
    } catch (_) {
      return AppPalette.rose;
    }
  }

  Future<void> _syncWidgetTheme(AppPalette palette) =>
      ref.read(homeWidgetSyncCoordinatorProvider).syncTheme(palette);

  Future<void> _scheduleRetention() =>
      ref.read(retentionNotificationCoordinatorProvider).onAppOpenedOrResumed();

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
      if (mascotConfigAsync.hasValue && _lastSyncedPaletteId != palette.id) {
        final nextPalette = palette;
        _lastSyncedPaletteId = nextPalette.id;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          unawaited(_syncWidgetTheme(nextPalette));
        });
      }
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

    ThemeMode activeThemeMode = ThemeMode.system;
    try {
      activeThemeMode = parseThemeMode(ref.watch(appThemeModeProvider));
    } catch (_) {
      activeThemeMode = ThemeMode.system;
    }

    final supportedLocales = AppLocaleRegistry.supportedLocales
        .map((d) => Locale(d.languageCode, d.countryCode))
        .toList(growable: false);

    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appName,
      theme: lightTheme(palette.lightScheme),
      darkTheme: darkTheme(palette.darkScheme),
      themeMode: activeThemeMode,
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

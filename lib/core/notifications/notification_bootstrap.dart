import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

const MethodChannel _timezoneChannel = MethodChannel(
  'br.com.innominata.mysweethome/timezone',
);

/// Explicit allowlist of routes that notification tap payloads may open.
const Set<String> kAllowedNotificationRoutes = {
  '/',
  '/tarefas',
  '/calendario',
  '/contas',
  '/despesas',
  '/despesas/nova',
  '/orcamento',
  '/listas',
  '/compras',
  '/compras/nova',
  '/produtos',
  '/receitas',
  '/ocr',
  '/checklist',
  '/estoque',
  '/economia',
  '/busca',
  '/settings',
  '/settings/casa',
  '/mascot/customize',
};

/// Callback invoked when the user taps a local notification.
typedef NotificationTapHandler = void Function(String? payload);

NotificationTapHandler? _notificationTapHandler;

/// Returns the currently registered [NotificationTapHandler], if any.
NotificationTapHandler? get notificationTapHandler => _notificationTapHandler;

/// Registers or clears the active [NotificationTapHandler].
void setNotificationTapHandler(NotificationTapHandler? handler) {
  _notificationTapHandler = handler;
}

/// Dispatches a tapped notification [payload] to [notificationTapHandler].
void dispatchNotificationTap(String? payload) {
  _notificationTapHandler?.call(payload);
}

/// Validates a notification [payload] against [kAllowedNotificationRoutes].
///
/// Returns `null` when [payload] is `null`, blank, or not allowlisted.
String? resolveNotificationRoute(String? payload) {
  if (payload == null) return null;
  final trimmed = payload.trim();
  if (trimmed.isEmpty) return null;
  return kAllowedNotificationRoutes.contains(trimmed) ? trimmed : null;
}

/// Initializes timezone data, configures `tz.local`, and initializes the local
/// notifications plugin safely.
Future<void> initializeLocalNotifications(
  FlutterLocalNotificationsPlugin plugin, {
  Future<String?> Function()? timezoneLoader,
  void Function(NotificationResponse)? onNotificationTap,
  void Function(Object error, StackTrace? stackTrace)? onError,
  Clock clock = const SystemClock(),
}) async {
  try {
    tz_data.initializeTimeZones();
    await _configureLocalTimezone(timezoneLoader: timezoneLoader, clock: clock);
  } catch (error, stackTrace) {
    _reportError(onError, error, stackTrace);
  }

  try {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );
    await plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: onNotificationTap,
    );
  } catch (error, stackTrace) {
    _reportError(onError, error, stackTrace);
  }
}

void _reportError(
  void Function(Object error, StackTrace? stackTrace)? onError,
  Object error,
  StackTrace stackTrace,
) {
  if (onError != null) {
    onError(error, stackTrace);
  } else if (kDebugMode) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'notifications',
        context: ErrorDescription('during notification initialization'),
      ),
    );
  }
}

Future<void> _configureLocalTimezone({
  Future<String?> Function()? timezoneLoader,
  required Clock clock,
}) async {
  String? tzName;
  try {
    tzName =
        await (timezoneLoader?.call() ??
            _timezoneChannel.invokeMethod<String>('getLocalTimezone'));
  } catch (_) {
    tzName = null;
  }

  if (tzName != null &&
      tzName.isNotEmpty &&
      tz.timeZoneDatabase.locations.containsKey(tzName)) {
    tz.setLocalLocation(tz.getLocation(tzName));
    return;
  }

  final offset = clock.nowLocal().timeZoneOffset;
  for (final location in tz.timeZoneDatabase.locations.values) {
    if (location.currentTimeZone.offset == offset) {
      tz.setLocalLocation(location);
      return;
    }
  }
}

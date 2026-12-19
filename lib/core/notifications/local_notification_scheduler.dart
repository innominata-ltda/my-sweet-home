import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:my_sweet_home/core/notifications/exact_alarm_permission_port.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/notifications/notification_scheduler_port.dart';
import 'package:my_sweet_home/core/notifications/scheduled_notification.dart';
import 'package:timezone/timezone.dart' as tz;

/// Returns a deterministic non-negative 31-bit notification ID using FNV-1a.
int stableNotificationId(String id) {
  int hash = 0x811c9dc5;
  for (final codeUnit in id.codeUnits) {
    hash ^= codeUnit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash & 0x7fffffff;
}

class LocalNotificationScheduler implements NotificationSchedulerPort {
  static const String remindersChannelId = 'my_sweet_home_reminders';

  final FlutterLocalNotificationsPlugin _plugin;
  final ExactAlarmPermissionPort? exactAlarmPermission;
  final Iterable<Future<Result<void, Failure>> Function()> reschedulers;
  final String channelName;
  final String channelDescription;

  LocalNotificationScheduler(
    this._plugin, {
    this.exactAlarmPermission,
    this.reschedulers = const [],
    this.channelName = 'Reminders',
    this.channelDescription = 'Due date reminders and notifications',
  });

  NotificationDetails _buildNotificationDetails() {
    final androidDetails = AndroidNotificationDetails(
      remindersChannelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.high,
      priority: Priority.high,
    );
    const iosDetails = DarwinNotificationDetails();
    return NotificationDetails(android: androidDetails, iOS: iosDetails);
  }

  @override
  Future<Result<void, Failure>> schedule(ScheduledNotification n) async {
    try {
      final details = _buildNotificationDetails();
      final int notificationId = stableNotificationId(n.id);

      // Convert UTC instants directly into tz.local; for local DateTimes,
      // preserve the explicit local wall-clock components.
      final tzDate = n.scheduledAt.isUtc
          ? tz.TZDateTime.from(n.scheduledAt, tz.local)
          : tz.TZDateTime(
              tz.local,
              n.scheduledAt.year,
              n.scheduledAt.month,
              n.scheduledAt.day,
              n.scheduledAt.hour,
              n.scheduledAt.minute,
              n.scheduledAt.second,
            );

      final bool canScheduleExact =
          exactAlarmPermission == null ||
          await exactAlarmPermission!.canScheduleExact();

      final scheduleMode = canScheduleExact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;

      await _plugin.zonedSchedule(
        id: notificationId,
        title: n.title,
        body: n.body,
        scheduledDate: tzDate,
        notificationDetails: details,
        androidScheduleMode: scheduleMode,
        payload: n.payload,
      );

      return const Ok(null);
    } catch (e) {
      return Err(
        StorageFailure(detail: 'Failed to schedule notification', cause: e),
      );
    }
  }

  @override
  Future<Result<void, Failure>> show(ScheduledNotification n) async {
    try {
      final details = _buildNotificationDetails();
      final int notificationId = stableNotificationId(n.id);

      await _plugin.show(
        id: notificationId,
        title: n.title,
        body: n.body,
        notificationDetails: details,
        payload: n.payload,
      );

      return const Ok(null);
    } catch (e) {
      return Err(
        StorageFailure(detail: 'Failed to show notification', cause: e),
      );
    }
  }

  @override
  Future<Result<void, Failure>> cancel(String id) async {
    try {
      await _plugin.cancel(id: stableNotificationId(id));
      return const Ok(null);
    } catch (e) {
      return Err(
        StorageFailure(detail: 'Failed to cancel notification', cause: e),
      );
    }
  }

  @override
  Future<List<ScheduledNotification>> pending() async {
    try {
      final requests = await _plugin.pendingNotificationRequests();
      return requests
          .map(
            (r) => ScheduledNotification(
              id: r.id.toString(),
              title: r.title ?? '',
              body: r.body ?? '',
              scheduledAt: DateTime.fromMillisecondsSinceEpoch(0),
              payload: r.payload,
            ),
          )
          .toList();
    } catch (e) {
      return [];
    }
  }

  @override
  Future<PermissionState> permission() async {
    try {
      final platform = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (platform != null) {
        final hasPermission = await platform.areNotificationsEnabled();
        return hasPermission == true
            ? PermissionState.granted
            : PermissionState.denied;
      }

      final iosPlatform = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (iosPlatform != null) {
        final result = await iosPlatform.checkPermissions();
        return result?.isEnabled == true
            ? PermissionState.granted
            : PermissionState.denied;
      }

      return PermissionState.denied;
    } catch (e) {
      return PermissionState.denied;
    }
  }

  @override
  Future<PermissionState> requestPermission() async {
    try {
      final platform = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (platform != null) {
        final granted = await platform.requestNotificationsPermission();
        return granted == true
            ? PermissionState.granted
            : PermissionState.denied;
      }

      final iosPlatform = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (iosPlatform != null) {
        final granted = await iosPlatform.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted == true
            ? PermissionState.granted
            : PermissionState.denied;
      }

      return PermissionState.denied;
    } catch (_) {
      return PermissionState.denied;
    }
  }

  @override
  Future<Result<void, Failure>> rescheduleAllAfterBoot() async {
    for (final rescheduler in reschedulers) {
      final result = await rescheduler();
      if (result.isErr) {
        return result;
      }
    }
    return const Ok(null);
  }
}

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/core/notifications/local_notification_scheduler.dart';
import 'package:my_sweet_home/core/notifications/scheduled_notification.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../fakes/fake_exact_alarm_permission.dart';

class MockFlutterLocalNotificationsPlugin extends Mock
    implements FlutterLocalNotificationsPlugin {}

class MockIOSFlutterLocalNotificationsPlugin extends Mock
    implements IOSFlutterLocalNotificationsPlugin {}

NotificationsEnabledOptions _iosOptions({required bool isEnabled}) {
  return NotificationsEnabledOptions(
    isEnabled: isEnabled,
    isSoundEnabled: isEnabled,
    isAlertEnabled: isEnabled,
    isBadgeEnabled: isEnabled,
    isProvisionalEnabled: false,
    isCriticalEnabled: false,
    isProvidesAppNotificationSettingsEnabled: false,
  );
}

void main() {
  late MockFlutterLocalNotificationsPlugin plugin;

  setUpAll(() {
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('America/Sao_Paulo'));
    registerFallbackValue(tz.TZDateTime.now(tz.local));
    registerFallbackValue(const NotificationDetails());
    registerFallbackValue(AndroidScheduleMode.exactAllowWhileIdle);
    registerFallbackValue(AndroidScheduleMode.inexactAllowWhileIdle);
  });

  setUp(() {
    plugin = MockFlutterLocalNotificationsPlugin();
  });

  test('schedule calls zonedSchedule with correct parameters', () async {
    final scheduler = LocalNotificationScheduler(plugin);
    final notification = ScheduledNotification(
      id: 'test_id',
      title: 'Title',
      body: 'Body',
      scheduledAt: DateTime(2026, 1, 1, 10, 0),
    );

    when(
      () => plugin.zonedSchedule(
        id: any(named: 'id'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        scheduledDate: any(named: 'scheduledDate'),
        notificationDetails: any(named: 'notificationDetails'),
        androidScheduleMode: any(named: 'androidScheduleMode'),
      ),
    ).thenAnswer((_) async {});

    final result = await scheduler.schedule(notification);

    expect(result.isOk, true);
    verify(
      () => plugin.zonedSchedule(
        id: stableNotificationId(notification.id),
        title: 'Title',
        body: 'Body',
        scheduledDate: any(named: 'scheduledDate', that: isA<tz.TZDateTime>()),
        notificationDetails: any(named: 'notificationDetails'),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      ),
    ).called(1);
  });

  test('schedule converts UTC scheduledAt into tz.local instant', () async {
    final scheduler = LocalNotificationScheduler(plugin);
    final utcTime = DateTime.utc(2026, 6, 15, 15, 0);
    final notification = ScheduledNotification(
      id: 'utc_id',
      title: 'UTC Title',
      body: 'UTC Body',
      scheduledAt: utcTime,
    );

    tz.TZDateTime? captured;
    when(
      () => plugin.zonedSchedule(
        id: any(named: 'id'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        scheduledDate: any(named: 'scheduledDate'),
        notificationDetails: any(named: 'notificationDetails'),
        androidScheduleMode: any(named: 'androidScheduleMode'),
      ),
    ).thenAnswer((invocation) async {
      captured = invocation.namedArguments[#scheduledDate] as tz.TZDateTime;
    });

    final result = await scheduler.schedule(notification);

    expect(result.isOk, isTrue);
    expect(captured, isNotNull);
    expect(captured!.location, tz.local);
    expect(captured!.toUtc(), utcTime);
    // America/Sao_Paulo is UTC-3 in June
    expect(captured!.year, 2026);
    expect(captured!.month, 6);
    expect(captured!.day, 15);
    expect(captured!.hour, 12);
    expect(captured!.minute, 0);
  });

  test(
    'schedule preserves local wall-clock components for local DateTime',
    () async {
      final scheduler = LocalNotificationScheduler(plugin);
      final localTime = DateTime(2026, 6, 15, 10, 30, 15);
      final notification = ScheduledNotification(
        id: 'local_id',
        title: 'Local Title',
        body: 'Local Body',
        scheduledAt: localTime,
      );

      tz.TZDateTime? captured;
      when(
        () => plugin.zonedSchedule(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          scheduledDate: any(named: 'scheduledDate'),
          notificationDetails: any(named: 'notificationDetails'),
          androidScheduleMode: any(named: 'androidScheduleMode'),
        ),
      ).thenAnswer((invocation) async {
        captured = invocation.namedArguments[#scheduledDate] as tz.TZDateTime;
      });

      final result = await scheduler.schedule(notification);

      expect(result.isOk, isTrue);
      expect(captured, isNotNull);
      expect(captured!.location, tz.local);
      expect(captured!.year, 2026);
      expect(captured!.month, 6);
      expect(captured!.day, 15);
      expect(captured!.hour, 10);
      expect(captured!.minute, 30);
      expect(captured!.second, 15);
    },
  );

  test('CA-4.5: schedule uses inexactAllowWhileIdle when exactAlarmPermission returns false', () async {
    final fakePermission = FakeExactAlarmPermission(false);
    final scheduler = LocalNotificationScheduler(
      plugin,
      exactAlarmPermission: fakePermission,
    );
    final notification = ScheduledNotification(
      id: 'test_inexact',
      title: 'Inexact Title',
      body: 'Inexact Body',
      scheduledAt: DateTime(2026, 1, 1, 10, 0),
    );

    when(
      () => plugin.zonedSchedule(
        id: any(named: 'id'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        scheduledDate: any(named: 'scheduledDate'),
        notificationDetails: any(named: 'notificationDetails'),
        androidScheduleMode: any(named: 'androidScheduleMode'),
      ),
    ).thenAnswer((_) async {});

    final result = await scheduler.schedule(notification);

    expect(result.isOk, true);
    verify(
      () => plugin.zonedSchedule(
        id: stableNotificationId(notification.id),
        title: 'Inexact Title',
        body: 'Inexact Body',
        scheduledDate: any(named: 'scheduledDate', that: isA<tz.TZDateTime>()),
        notificationDetails: any(named: 'notificationDetails'),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      ),
    ).called(1);
  });

  test('cancel calls plugin.cancel with stable notification ID', () async {
    final scheduler = LocalNotificationScheduler(plugin);
    when(() => plugin.cancel(id: any(named: 'id'))).thenAnswer((_) async {});

    final result = await scheduler.cancel('test_id');

    expect(result.isOk, true);
    verify(() => plugin.cancel(id: stableNotificationId('test_id'))).called(1);
  });

  group('stableNotificationId', () {
    test('returns deterministic non-negative 31-bit values', () {
      const inputs = [
        '',
        'retention_fib_3',
        'task_1',
        'bill_1_advance',
        'unicode_🔔_lembrete',
        'a_very_long_notification_identifier_string_1234567890_abcdef',
      ];

      for (final input in inputs) {
        final first = stableNotificationId(input);
        final second = stableNotificationId(input);

        expect(first, equals(second));
        expect(first, greaterThanOrEqualTo(0));
        expect(first, lessThanOrEqualTo(0x7fffffff));
      }

      expect(stableNotificationId(''), equals(0x811c9dc5 & 0x7fffffff));
    });

    test('produces distinct IDs for common notification IDs', () {
      final ids = [
        'retention_fib_3',
        'task_1',
        'bill_1_advance',
      ].map(stableNotificationId).toSet();

      expect(ids.length, equals(3));
    });

    test('schedule and cancel pass the same deterministic ID', () async {
      final scheduler = LocalNotificationScheduler(plugin);
      final notification = ScheduledNotification(
        id: 'bill_1_advance',
        title: 'Bill due',
        body: 'Due soon',
        scheduledAt: DateTime(2026, 5, 1, 9, 0),
      );

      int? scheduledId;
      int? cancelledId;

      when(
        () => plugin.zonedSchedule(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          scheduledDate: any(named: 'scheduledDate'),
          notificationDetails: any(named: 'notificationDetails'),
          androidScheduleMode: any(named: 'androidScheduleMode'),
        ),
      ).thenAnswer((invocation) async {
        scheduledId = invocation.namedArguments[#id] as int;
      });
      when(() => plugin.cancel(id: any(named: 'id')))
          .thenAnswer((invocation) async {
            cancelledId = invocation.namedArguments[#id] as int;
          });

      final scheduleResult = await scheduler.schedule(notification);
      final cancelResult = await scheduler.cancel(notification.id);

      expect(scheduleResult.isOk, isTrue);
      expect(cancelResult.isOk, isTrue);
      expect(scheduledId, equals(stableNotificationId(notification.id)));
      expect(cancelledId, equals(scheduledId));
    });
  });

  test('schedule and cancel return Err on plugin exception', () async {
    final scheduler = LocalNotificationScheduler(plugin);
    final notification = ScheduledNotification(
      id: 'err_id',
      title: 'T',
      body: 'B',
      scheduledAt: DateTime(2026, 1, 1),
    );

    when(
      () => plugin.zonedSchedule(
        id: any(named: 'id'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        scheduledDate: any(named: 'scheduledDate'),
        notificationDetails: any(named: 'notificationDetails'),
        androidScheduleMode: any(named: 'androidScheduleMode'),
      ),
    ).thenThrow(Exception('Schedule fail'));
    expect((await scheduler.schedule(notification)).isErr, isTrue);

    when(() => plugin.cancel(id: any(named: 'id')))
        .thenThrow(Exception('Cancel fail'));
    expect((await scheduler.cancel('err_id')).isErr, isTrue);
  });

  test('schedule forwards payload to zonedSchedule', () async {
    final scheduler = LocalNotificationScheduler(plugin);
    final notification = ScheduledNotification(
      id: 'payload_id',
      title: 'Task',
      body: 'Due now',
      scheduledAt: DateTime(2026, 1, 1, 10, 0),
      payload: '/tarefas',
    );

    when(
      () => plugin.zonedSchedule(
        id: any(named: 'id'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        scheduledDate: any(named: 'scheduledDate'),
        notificationDetails: any(named: 'notificationDetails'),
        androidScheduleMode: any(named: 'androidScheduleMode'),
        payload: any(named: 'payload'),
      ),
    ).thenAnswer((_) async {});

    final result = await scheduler.schedule(notification);

    expect(result.isOk, isTrue);
    verify(
      () => plugin.zonedSchedule(
        id: stableNotificationId(notification.id),
        title: 'Task',
        body: 'Due now',
        scheduledDate: any(named: 'scheduledDate', that: isA<tz.TZDateTime>()),
        notificationDetails: any(named: 'notificationDetails'),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: '/tarefas',
      ),
    ).called(1);
  });

  test('ScheduledNotification equality and hashCode include payload', () {
    final dt = DateTime(2026, 1, 1, 10, 0);
    final a = ScheduledNotification(
      id: '1',
      title: 'T',
      body: 'B',
      scheduledAt: dt,
      payload: '/tarefas',
    );
    final b = ScheduledNotification(
      id: '1',
      title: 'T',
      body: 'B',
      scheduledAt: dt,
      payload: '/tarefas',
    );
    final c = ScheduledNotification(
      id: '1',
      title: 'T',
      body: 'B',
      scheduledAt: dt,
      payload: '/contas',
    );

    expect(a, equals(b));
    expect(a.hashCode, equals(b.hashCode));
    expect(a, isNot(equals(c)));
  });

  test('pending returns mapped requests and empty list on error', () async {
    final scheduler = LocalNotificationScheduler(plugin);
    when(() => plugin.pendingNotificationRequests()).thenAnswer(
      (_) async => [
        const PendingNotificationRequest(123, 'Title', 'Body', 'payload'),
      ],
    );

    final result = await scheduler.pending();

    expect(result.length, 1);
    expect(result.first.id, '123');
    expect(result.first.title, 'Title');
    expect(result.first.body, 'Body');
    expect(result.first.payload, 'payload');

    when(() => plugin.pendingNotificationRequests())
        .thenThrow(Exception('Pending fail'));
    expect(await scheduler.pending(), isEmpty);
  });

  test('permission checks android and ios platforms', () async {
    final scheduler = LocalNotificationScheduler(plugin);

    when(
      () => plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >(),
    ).thenReturn(null);
    when(
      () => plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >(),
    ).thenReturn(null);

    expect(await scheduler.permission(), PermissionState.denied);
  });

  group('iOS permission()', () {
    late MockIOSFlutterLocalNotificationsPlugin iosPlugin;
    late LocalNotificationScheduler scheduler;

    setUp(() {
      iosPlugin = MockIOSFlutterLocalNotificationsPlugin();
      scheduler = LocalNotificationScheduler(plugin);

      when(
        () => plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >(),
      ).thenReturn(null);
      when(
        () => plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >(),
      ).thenReturn(iosPlugin);
    });

    test(
      'returns granted when checkPermissions is enabled without requesting',
      () async {
        when(() => iosPlugin.checkPermissions())
            .thenAnswer((_) async => _iosOptions(isEnabled: true));

        final result = await scheduler.permission();

        expect(result, PermissionState.granted);
        verify(() => iosPlugin.checkPermissions()).called(1);
        verifyNever(
          () => iosPlugin.requestPermissions(
            alert: any(named: 'alert'),
            badge: any(named: 'badge'),
            sound: any(named: 'sound'),
            provisional: any(named: 'provisional'),
            critical: any(named: 'critical'),
            providesAppNotificationSettings: any(
              named: 'providesAppNotificationSettings',
            ),
          ),
        );
      },
    );

    test('returns denied when checkPermissions is disabled', () async {
      when(() => iosPlugin.checkPermissions())
          .thenAnswer((_) async => _iosOptions(isEnabled: false));

      final result = await scheduler.permission();

      expect(result, PermissionState.denied);
      verify(() => iosPlugin.checkPermissions()).called(1);
      verifyNever(
        () => iosPlugin.requestPermissions(
          alert: any(named: 'alert'),
          badge: any(named: 'badge'),
          sound: any(named: 'sound'),
          provisional: any(named: 'provisional'),
          critical: any(named: 'critical'),
          providesAppNotificationSettings: any(
            named: 'providesAppNotificationSettings',
          ),
        ),
      );
    });

    test('returns denied when checkPermissions returns null', () async {
      when(() => iosPlugin.checkPermissions()).thenAnswer((_) async => null);

      expect(await scheduler.permission(), PermissionState.denied);
      verify(() => iosPlugin.checkPermissions()).called(1);
    });

    test('returns denied when checkPermissions throws', () async {
      when(() => iosPlugin.checkPermissions())
          .thenThrow(Exception('Permission check failed'));

      expect(await scheduler.permission(), PermissionState.denied);
      verify(() => iosPlugin.checkPermissions()).called(1);
    });
  });

  test('ScheduledNotification equality and hashCode', () {
    final now = DateTime(2026, 1, 1);
    final n1 = ScheduledNotification(
      id: '1',
      title: 'T',
      body: 'B',
      scheduledAt: now,
    );
    final n2 = ScheduledNotification(
      id: '1',
      title: 'T',
      body: 'B',
      scheduledAt: now,
    );
    final n3 = ScheduledNotification(
      id: '2',
      title: 'T',
      body: 'B',
      scheduledAt: now,
    );

    expect(n1, equals(n2));
    expect(n1.hashCode, equals(n2.hashCode));
    expect(n1 == n3, isFalse);
  });

  test('rescheduleAllAfterBoot success when all succeed', () async {
    final scheduler = LocalNotificationScheduler(
      plugin,
      reschedulers: [() async => const Ok(null)],
    );
    final result = await scheduler.rescheduleAllAfterBoot();
    expect(result.isOk, isTrue);
  });

  test(
    'rescheduleAllAfterBoot calls all reschedulers and stops on error',
    () async {
      int count1 = 0;
      int count2 = 0;
      int count3 = 0;

      final scheduler = LocalNotificationScheduler(
        plugin,
        reschedulers: [
          () async {
            count1++;
            return const Ok(null);
          },
          () async {
            count2++;
            return Err(StorageFailure(detail: 'Error'));
          },
          () async {
            count3++;
            return const Ok(null);
          },
        ],
      );

      final result = await scheduler.rescheduleAllAfterBoot();

      expect(result.isErr, true);
      expect(count1, 1);
      expect(count2, 1);
      expect(count3, 0); // Stops early
    },
  );

  test(
    'show calls plugin.show with stableNotificationId, details, and payload',
    () async {
      final scheduler = LocalNotificationScheduler(plugin);
      final notification = ScheduledNotification(
        id: 'sync_household_updated',
        title: 'Household synced',
        body: '3 changes received',
        scheduledAt: DateTime.utc(2026, 12, 19, 12, 0),
        payload: '/settings/casa',
      );

      when(
        () => plugin.show(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          notificationDetails: any(named: 'notificationDetails'),
          payload: any(named: 'payload'),
        ),
      ).thenAnswer((_) async {});

      final result = await scheduler.show(notification);

      expect(result.isOk, isTrue);
      verify(
        () => plugin.show(
          id: stableNotificationId(notification.id),
          title: 'Household synced',
          body: '3 changes received',
          notificationDetails: any(
            named: 'notificationDetails',
            that: isA<NotificationDetails>().having(
              (d) => d.android?.channelId,
              'channelId',
              LocalNotificationScheduler.remindersChannelId,
            ),
          ),
          payload: '/settings/casa',
        ),
      ).called(1);
    },
  );

  test('show returns StorageFailure when plugin.show throws', () async {
    final scheduler = LocalNotificationScheduler(plugin);
    final notification = ScheduledNotification(
      id: 'sync_household_failed',
      title: 'Sync failed',
      body: 'Could not sync',
      scheduledAt: DateTime.utc(2026, 12, 19, 12, 0),
      payload: '/settings/casa',
    );

    when(
      () => plugin.show(
        id: any(named: 'id'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        notificationDetails: any(named: 'notificationDetails'),
        payload: any(named: 'payload'),
      ),
    ).thenThrow(Exception('Show failed'));

    final result = await scheduler.show(notification);

    expect(result.isErr, isTrue);
    expect(result.failureOrNull, isA<StorageFailure>());
  });
}

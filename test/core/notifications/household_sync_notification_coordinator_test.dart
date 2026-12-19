import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/notifications/household_sync_notification_coordinator.dart';
import 'package:my_sweet_home/core/notifications/scheduled_notification.dart';
import 'package:my_sweet_home/core/result/result.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/recording_scheduler.dart';

void main() {
  late RecordingScheduler scheduler;
  late StreamController<SyncNotificationStatusEvent> statusController;
  late StreamController<List<SyncNotificationMember>> membersController;
  late bool enabled;
  late List<Object> reportedErrors;
  late HouseholdSyncNotificationCoordinator coordinator;

  final fixedUtc = DateTime.utc(2026, 12, 19, 14, 0);

  SyncNotificationMessages testMessages() => SyncNotificationMessages(
    updatedTitle: 'Household updated',
    updatedBody: (count) => '$count changes received.',
    failedTitle: 'Household sync failed',
    failedBody: 'Could not sync after multiple attempts.',
    memberJoinedTitle: 'New household member',
    memberJoinedBody: (name) => '$name joined your household.',
  );

  Future<void> flush() async {
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
  }

  Future<void> emitStatus({
    bool synced = false,
    int applied = 0,
    int failures = 0,
  }) async {
    statusController.add(
      SyncNotificationStatusEvent(
        isSynced: synced,
        appliedChangesCount: applied,
        consecutiveFailures: failures,
      ),
    );
    await flush();
  }

  setUp(() {
    scheduler = RecordingScheduler();
    statusController = StreamController.broadcast();
    membersController = StreamController.broadcast();
    enabled = true;
    reportedErrors = [];
    coordinator = HouseholdSyncNotificationCoordinator(
      scheduler: scheduler,
      statusStream: statusController.stream,
      membersStream: membersController.stream,
      isEnabled: () async => enabled,
      messages: testMessages,
      clock: FakeClock(fixedUtc),
      onError: (error, _) => reportedErrors.add(error),
    )..start();
  });

  tearDown(() async {
    await coordinator.stop();
    await statusController.close();
    await membersController.close();
  });

  test('start is idempotent and stop cancels subscriptions', () async {
    coordinator.start();
    await coordinator.stop();
    await emitStatus(synced: true, applied: 2);
    expect(scheduler.shown, isEmpty);
  });

  test('emits updated notification when synced with applied changes', () async {
    await emitStatus(synced: true, applied: 4);
    expect(scheduler.shown, hasLength(1));
    final n = scheduler.shown.single;
    expect(n.id, HouseholdSyncNotificationCoordinator.updatedNotificationId);
    expect(n.title, 'Household updated');
    expect(n.body, '4 changes received.');
    expect(n.payload, '/settings/casa');
    expect(n.scheduledAt, fixedUtc);
    expect(scheduler.requestPermissionCalls, 0);
  });

  test('skips updated notification when appliedChangesCount is zero', () async {
    await emitStatus(synced: true);
    expect(scheduler.shown, isEmpty);
  });

  test(
    'emits single failure notification per streak and resets on recovery',
    () async {
      await emitStatus(failures: 1);
      await emitStatus(failures: 2);
      expect(scheduler.shown, isEmpty);

      await emitStatus(failures: 3);
      expect(scheduler.shown, hasLength(1));
      expect(
        scheduler.shown.single.id,
        HouseholdSyncNotificationCoordinator.failedNotificationId,
      );
      expect(scheduler.shown.single.payload, '/settings/casa');

      await emitStatus(failures: 4);
      await emitStatus(failures: 5);
      expect(scheduler.shown, hasLength(1));

      await emitStatus(synced: true);
      await emitStatus(failures: 3);
      expect(scheduler.shown, hasLength(2));
    },
  );

  test(
    'ignores initial member snapshot and notifies on newly joined members',
    () async {
      const alice = SyncNotificationMember(id: 'm1', name: 'Alice');
      const bob = SyncNotificationMember(id: 'm2', name: 'Bob');
      membersController.add(const [alice]);
      await flush();
      expect(scheduler.shown, isEmpty);

      membersController.add(const [alice, bob]);
      await flush();
      expect(scheduler.shown, hasLength(1));
      final n = scheduler.shown.single;
      expect(n.id, 'sync_member_joined_m2');
      expect(n.title, 'New household member');
      expect(n.body, 'Bob joined your household.');
      expect(n.payload, '/settings/casa');

      membersController.add(const [alice, bob]);
      await flush();
      expect(scheduler.shown, hasLength(1));
    },
  );

  test('skips all notifications when setting is disabled', () async {
    enabled = false;
    membersController.add(const [SyncNotificationMember(id: 'm1', name: 'A')]);
    await flush();
    await emitStatus(synced: true, applied: 3);
    await emitStatus(failures: 3);
    membersController.add(const [
      SyncNotificationMember(id: 'm1', name: 'A'),
      SyncNotificationMember(id: 'm2', name: 'B'),
    ]);
    await flush();
    expect(scheduler.shown, isEmpty);
    expect(scheduler.requestPermissionCalls, 0);
  });

  test('skips all notifications when permission is denied', () async {
    scheduler.setPermission(PermissionState.denied);
    membersController.add(const [SyncNotificationMember(id: 'm1', name: 'A')]);
    await flush();
    await emitStatus(synced: true, applied: 2);
    membersController.add(const [
      SyncNotificationMember(id: 'm1', name: 'A'),
      SyncNotificationMember(id: 'm2', name: 'B'),
    ]);
    await flush();
    expect(scheduler.shown, isEmpty);
    expect(scheduler.requestPermissionCalls, 0);
  });

  test('reports show() failures and stream errors without crashing', () async {
    scheduler.showResult = const Err(StorageFailure(detail: 'notify boom'));
    await emitStatus(synced: true, applied: 1);
    expect(reportedErrors, hasLength(1));
    expect(reportedErrors.single, isA<StorageFailure>());

    membersController.addError(StateError('stream boom'));
    statusController.addError(StateError('status boom'));
    await flush();
    expect(reportedErrors, hasLength(3));
    expect(reportedErrors[1], isA<StateError>());
    expect(reportedErrors[2], isA<StateError>());
  });
}

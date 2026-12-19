import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:my_sweet_home/core/notifications/household_sync_notification_models.dart';
import 'package:my_sweet_home/core/notifications/notification_scheduler_port.dart';
import 'package:my_sweet_home/core/notifications/scheduled_notification.dart';
import 'package:my_sweet_home/core/time/clock.dart';

export 'package:my_sweet_home/core/notifications/household_sync_notification_models.dart';

/// Emits immediate, throttled local notifications for household sync updates,
/// repeated sync failures, and newly joined members.
///
/// Never calls `scheduler.requestPermission()`.
class HouseholdSyncNotificationCoordinator {
  static const String routePayload = '/settings/casa';
  static const String updatedNotificationId = 'sync_household_updated';
  static const String failedNotificationId = 'sync_household_failed';
  static const String memberJoinedIdPrefix = 'sync_member_joined_';
  static const int failureThreshold = 3;

  final NotificationSchedulerPort _scheduler;
  final Stream<SyncNotificationStatusEvent> _statusStream;
  final Stream<List<SyncNotificationMember>> _membersStream;
  final Future<bool> Function() _isEnabled;
  final SyncNotificationMessages Function() _messages;
  final Clock _clock;
  final void Function(Object error, StackTrace? stackTrace)? _onError;

  StreamSubscription<SyncNotificationStatusEvent>? _statusSub;
  StreamSubscription<List<SyncNotificationMember>>? _membersSub;
  bool _failureNotified = false;
  bool _membersInitialized = false;
  final Set<String> _knownMemberIds = <String>{};

  HouseholdSyncNotificationCoordinator({
    required NotificationSchedulerPort scheduler,
    required Stream<SyncNotificationStatusEvent> statusStream,
    required Stream<List<SyncNotificationMember>> membersStream,
    required Future<bool> Function() isEnabled,
    required SyncNotificationMessages Function() messages,
    Clock clock = const SystemClock(),
    void Function(Object error, StackTrace? stackTrace)? onError,
  }) : _scheduler = scheduler,
       _statusStream = statusStream,
       _membersStream = membersStream,
       _isEnabled = isEnabled,
       _messages = messages,
       _clock = clock,
       _onError = onError;

  /// Begins listening to sync status and household member streams.
  ///
  /// Calling [start] while already started is a no-op.
  void start() {
    if (_statusSub != null || _membersSub != null) return;
    _statusSub = _statusStream.listen(
      (event) => unawaited(_handleStatus(event)),
      onError: _reportError,
    );
    _membersSub = _membersStream.listen(
      (members) => unawaited(_handleMembers(members)),
      onError: _reportError,
    );
  }

  /// Cancels active stream subscriptions.
  Future<void> stop() async {
    final statusSub = _statusSub;
    final membersSub = _membersSub;
    _statusSub = null;
    _membersSub = null;
    await Future.wait([
      if (statusSub != null) statusSub.cancel(),
      if (membersSub != null) membersSub.cancel(),
    ]);
  }

  Future<void> _handleStatus(SyncNotificationStatusEvent event) async {
    try {
      if (event.consecutiveFailures == 0 || event.isSynced) {
        _failureNotified = false;
      }

      if (event.isSynced && event.appliedChangesCount > 0) {
        final copy = _messages();
        await _emitIfAllowed(
          id: updatedNotificationId,
          title: copy.updatedTitle,
          body: copy.updatedBody(event.appliedChangesCount),
        );
        return;
      }

      if (event.consecutiveFailures >= failureThreshold && !_failureNotified) {
        _failureNotified = true;
        final copy = _messages();
        await _emitIfAllowed(
          id: failedNotificationId,
          title: copy.failedTitle,
          body: copy.failedBody,
        );
      }
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
    }
  }

  Future<void> _handleMembers(List<SyncNotificationMember> members) async {
    try {
      if (!_membersInitialized) {
        _membersInitialized = true;
        _knownMemberIds
          ..clear()
          ..addAll(members.map((m) => m.id));
        return;
      }

      final newMembers = members
          .where((m) => !_knownMemberIds.contains(m.id))
          .toList(growable: false);
      _knownMemberIds
        ..clear()
        ..addAll(members.map((m) => m.id));

      if (newMembers.isEmpty) return;

      final copy = _messages();
      for (final member in newMembers) {
        await _emitIfAllowed(
          id: '$memberJoinedIdPrefix${member.id}',
          title: copy.memberJoinedTitle,
          body: copy.memberJoinedBody(member.name),
        );
      }
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
    }
  }

  Future<void> _emitIfAllowed({
    required String id,
    required String title,
    required String body,
  }) async {
    final enabled = await _isEnabled();
    if (!enabled) return;

    final perm = await _scheduler.permission();
    if (perm != PermissionState.granted) return;

    final result = await _scheduler.show(
      ScheduledNotification(
        id: id,
        title: title,
        body: body,
        scheduledAt: _clock.nowUtc(),
        payload: routePayload,
      ),
    );
    if (result.isErr) {
      final err = result.failureOrNull;
      if (err != null) {
        _reportError(err, StackTrace.current);
      }
    }
  }

  void _reportError(Object error, StackTrace? stackTrace) {
    final onError = _onError;
    if (onError != null) {
      onError(error, stackTrace);
    } else if (kDebugMode) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'notifications',
          context: ErrorDescription('during household sync notification'),
        ),
      );
    }
  }
}

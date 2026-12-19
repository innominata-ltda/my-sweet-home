/// Lightweight household sync snapshot consumed by
/// `HouseholdSyncNotificationCoordinator` without coupling `lib/core/` to
/// feature models.
final class SyncNotificationStatusEvent {
  final bool isSynced;
  final int appliedChangesCount;
  final int consecutiveFailures;

  const SyncNotificationStatusEvent({
    required this.isSynced,
    required this.appliedChangesCount,
    required this.consecutiveFailures,
  });
}

/// Lightweight household member descriptor consumed by
/// `HouseholdSyncNotificationCoordinator`.
final class SyncNotificationMember {
  final String id;
  final String name;

  const SyncNotificationMember({required this.id, required this.name});
}

/// Localized copy bundle used to build immediate household sync notifications.
final class SyncNotificationMessages {
  final String updatedTitle;
  final String Function(int count) updatedBody;
  final String failedTitle;
  final String failedBody;
  final String memberJoinedTitle;
  final String Function(String name) memberJoinedBody;

  const SyncNotificationMessages({
    required this.updatedTitle,
    required this.updatedBody,
    required this.failedTitle,
    required this.failedBody,
    required this.memberJoinedTitle,
    required this.memberJoinedBody,
  });
}

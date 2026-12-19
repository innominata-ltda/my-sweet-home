class ScheduledNotification {
  final String id;
  final String title;
  final String body;
  final DateTime scheduledAt;
  final String? payload;

  const ScheduledNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledAt,
    this.payload,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScheduledNotification &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          title == other.title &&
          body == other.body &&
          scheduledAt == other.scheduledAt &&
          payload == other.payload;

  @override
  int get hashCode => Object.hash(id, title, body, scheduledAt, payload);
}

enum PermissionState { granted, denied, permanentlyDenied }

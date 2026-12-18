library;

import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/sync/domain/ports/sync_transport_port.dart';

/// Lifecycle state of automatic household synchronization.
enum HouseholdSyncState { idle, syncing, error }

/// Immutable status snapshot exposed by `HouseholdSyncCoordinator`.
final class HouseholdSyncStatus {
  final HouseholdSyncState state;
  final DateTime? lastSyncedAt;
  final Failure? lastError;
  final SyncReport? lastReport;
  final int consecutiveFailures;

  const HouseholdSyncStatus({
    this.state = HouseholdSyncState.idle,
    this.lastSyncedAt,
    this.lastError,
    this.lastReport,
    this.consecutiveFailures = 0,
  });

  bool get isSyncing => state == HouseholdSyncState.syncing;

  HouseholdSyncStatus copyWith({
    HouseholdSyncState? state,
    DateTime? lastSyncedAt,
    Failure? lastError,
    bool clearLastError = false,
    SyncReport? lastReport,
    int? consecutiveFailures,
  }) {
    return HouseholdSyncStatus(
      state: state ?? this.state,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastError: clearLastError ? null : (lastError ?? this.lastError),
      lastReport: lastReport ?? this.lastReport,
      consecutiveFailures: consecutiveFailures ?? this.consecutiveFailures,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HouseholdSyncStatus &&
          runtimeType == other.runtimeType &&
          state == other.state &&
          lastSyncedAt == other.lastSyncedAt &&
          lastError == other.lastError &&
          lastReport == other.lastReport &&
          consecutiveFailures == other.consecutiveFailures;

  @override
  int get hashCode => Object.hash(
    state,
    lastSyncedAt,
    lastError,
    lastReport,
    consecutiveFailures,
  );
}

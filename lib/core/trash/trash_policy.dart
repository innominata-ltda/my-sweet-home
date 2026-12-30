/// Contract and single implementation of soft delete (trash).
///
/// RN-014: Soft delete MUST have a single contract ([TrashPolicy],
/// in `lib/core/`), used across all features. No per-feature trash implementations.
///
/// RN-015: Deleting MUST be logical (`deleted_at`), with 5-second undo
/// in the interface and 30-day retention. Sweeping expired items (> 30 days)
/// MUST run once per day, on first use of the day, and MUST be idempotent.
///
/// RN-016: Restoration MUST cascade through links: restoring a purchase
/// restores its generated expense; restoring a record MUST NOT leave
/// dangling references pointing to deleted rows.
library;

import 'package:my_sweet_home/core/result/result.dart';

// ---------------------------------------------------------------------------
// Trash ticket / entry models
// ---------------------------------------------------------------------------

/// Ticket issued upon performing soft delete to allow undo operations.
final class TrashTicket {
  const TrashTicket({
    required this.table,
    required this.id,
    required this.deletedAt,
    this.parentId,
  });

  /// Table name where record was soft-deleted.
  final String table;

  /// ID of the soft-deleted record.
  final String id;

  /// UTC timestamp when deletion occurred.
  final DateTime deletedAt;

  /// Parent ID or cascade link, if applicable.
  final String? parentId;

  /// Converts to [TrashEntry].
  TrashEntry toEntry() => TrashEntry(
    table: table,
    id: id,
    deletedAt: deletedAt,
    parentId: parentId,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrashTicket &&
          runtimeType == other.runtimeType &&
          table == other.table &&
          id == other.id &&
          deletedAt == other.deletedAt &&
          parentId == other.parentId;

  @override
  int get hashCode => Object.hash(table, id, deletedAt, parentId);

  @override
  String toString() =>
      'TrashTicket(table: $table, id: $id, deletedAt: $deletedAt, parentId: $parentId)';
}

/// Trash entry representing a soft-deleted record.
final class TrashEntry {
  const TrashEntry({
    required this.table,
    required this.id,
    required this.deletedAt,
    this.parentId,
  });

  final String table;
  final String id;
  final DateTime deletedAt;
  final String? parentId;

  /// Converts to [TrashTicket].
  TrashTicket toTicket() => TrashTicket(
    table: table,
    id: id,
    deletedAt: deletedAt,
    parentId: parentId,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrashEntry &&
          runtimeType == other.runtimeType &&
          table == other.table &&
          id == other.id &&
          deletedAt == other.deletedAt &&
          parentId == other.parentId;

  @override
  int get hashCode => Object.hash(table, id, deletedAt, parentId);

  @override
  String toString() =>
      'TrashEntry(table: $table, id: $id, deletedAt: $deletedAt, parentId: $parentId)';
}

// ---------------------------------------------------------------------------
// Trash policy contract (single application-wide contract — RN-014)
// ---------------------------------------------------------------------------

/// Application-wide soft delete contract.
abstract interface class TrashPolicy {
  /// Marks record as soft-deleted (`deleted_at`),
  /// cascading to dependent records when applicable (RN-015, RN-016).
  Future<Result<TrashTicket, Failure>> softDelete(String table, String id);

  /// Restores record and its cascading dependencies (RN-016).
  Future<Result<void, Failure>> restore(TrashTicket ticket);

  /// Sweeps and physically removes records past retention (> 30 days).
  ///
  /// Idempotent: running multiple times on the same day produces the same state.
  Future<Result<int, Failure>> sweepExpired();

  /// Time window for immediate UI undo (5 seconds — RN-015).
  Duration get undoWindow;

  /// Trash retention period before hard deletion (30 days — RN-015).
  Duration get retention;
}

// ---------------------------------------------------------------------------
// Drift implementation of trash policy
// ---------------------------------------------------------------------------

/// Implementation of [TrashPolicy] backed by Drift database ([AppDatabase]).

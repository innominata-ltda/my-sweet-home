import 'package:my_sweet_home/data/trash/drift_trash_restore.dart';
import 'package:my_sweet_home/data/trash/drift_trash_sweep.dart';
import 'package:drift/drift.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/core/trash/trash_policy.dart';
import 'package:my_sweet_home/data/database/database.dart';

final class DriftTrashPolicy implements TrashPolicy {
  DriftTrashPolicy({required this.db, required this.clock});

  DriftTrashPolicy.system({required this.db}) : clock = const SystemClock();

  final AppDatabase db;
  final Clock clock;

  static const Set<String> supportedTables = {'purchases', 'expenses', 'tasks'};

  @override
  Duration get undoWindow => const Duration(seconds: 5);

  @override
  Duration get retention => const Duration(days: 30);

  @override
  Future<Result<TrashTicket, Failure>> softDelete(
    String table,
    String id,
  ) async {
    final normalizedTable = table.trim().toLowerCase();
    if (!supportedTables.contains(normalizedTable)) {
      return Err(
        StorageFailure(detail: 'Table "$table" does not support soft delete'),
      );
    }

    try {
      final touchedTables = <String>{};
      final result = await db.transaction(() async {
        touchedTables.clear();
        final rows = await db
            .customSelect(
              'SELECT * FROM $normalizedTable WHERE id = ?;',
              variables: [Variable.withString(id)],
            )
            .get();

        if (rows.isEmpty) {
          return Err<TrashTicket, Failure>(
            NotFoundFailure(what: 'Record not found: $table.$id'),
          );
        }

        final now = clock.nowUtc();
        final nowIso = now.toIso8601String();
        String? parentId;

        if (normalizedTable == 'purchases') {
          final expenseId = rows.first.readNullable<String>('expense_id');
          await db.customStatement(
            'UPDATE purchases SET deleted_at = ? WHERE id = ?;',
            [nowIso, id],
          );
          touchedTables.add('purchases');
          if (expenseId != null) {
            await db.customStatement(
              'UPDATE expenses SET deleted_at = ? WHERE id = ? AND deleted_at IS NULL;',
              [nowIso, expenseId],
            );
            touchedTables.add('expenses');
          }
          await db.customStatement(
            'UPDATE expenses SET deleted_at = ? WHERE purchase_id = ? AND deleted_at IS NULL;',
            [nowIso, id],
          );
          touchedTables.add('expenses');
        } else if (normalizedTable == 'expenses') {
          parentId = rows.first.readNullable<String>('purchase_id');
          await db.customStatement(
            'UPDATE expenses SET deleted_at = ? WHERE id = ?;',
            [nowIso, id],
          );
          touchedTables.add('expenses');
          if (parentId != null) {
            await db.customStatement(
              'UPDATE purchases SET deleted_at = ? WHERE id = ? AND deleted_at IS NULL;',
              [nowIso, parentId],
            );
            touchedTables.add('purchases');
          }
          await db.customStatement(
            'UPDATE purchases SET deleted_at = ? WHERE expense_id = ? AND deleted_at IS NULL;',
            [nowIso, id],
          );
          touchedTables.add('purchases');
        } else if (normalizedTable == 'tasks') {
          await db.customStatement(
            'UPDATE tasks SET deleted_at = ? WHERE id = ?;',
            [nowIso, id],
          );
          touchedTables.add('tasks');
        }

        return Ok<TrashTicket, Failure>(
          TrashTicket(table: table, id: id, deletedAt: now, parentId: parentId),
        );
      });
      if (result.isOk && touchedTables.isNotEmpty) {
        db.notifyUpdates({
          for (final t in touchedTables)
            TableUpdate(t, kind: UpdateKind.update),
        });
      }
      return result;
    } catch (e) {
      return Err(
        StorageFailure(detail: 'Error deleting $table.$id: $e', cause: e),
      );
    }
  }

  @override
  @override
  Future<Result<void, Failure>> restore(TrashTicket ticket) =>
      restoreTrashTicket(db, ticket, supportedTables);

  @override
  Future<Result<int, Failure>> sweepExpired() =>
      sweepExpiredTrash(db, clock, retention);
}

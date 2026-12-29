import 'package:drift/drift.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/trash/trash_policy.dart';
import 'package:my_sweet_home/data/database/database.dart';

Future<Result<void, Failure>> restoreTrashTicket(
  AppDatabase db,
  TrashTicket ticket,
  Set<String> supportedTables,
) async {
  final normalizedTable = ticket.table.trim().toLowerCase();
  if (!supportedTables.contains(normalizedTable)) {
    return Err(
      StorageFailure(
        detail: 'Table "${ticket.table}" does not support soft delete',
      ),
    );
  }

  try {
    final touchedTables = <String>{};
    final result = await db.transaction(() async {
      touchedTables.clear();
      final rows = await db
          .customSelect(
            'SELECT * FROM $normalizedTable WHERE id = ?;',
            variables: [Variable.withString(ticket.id)],
          )
          .get();

      if (rows.isEmpty) {
        return Err<void, Failure>(
          NotFoundFailure(
            what: 'Record not found: ${ticket.table}.${ticket.id}',
          ),
        );
      }

      if (normalizedTable == 'purchases') {
        final expenseId = rows.first.readNullable<String>('expense_id');
        await db.customStatement(
          'UPDATE purchases SET deleted_at = NULL WHERE id = ?;',
          [ticket.id],
        );
        touchedTables.add('purchases');
        if (expenseId != null) {
          await db.customStatement(
            'UPDATE expenses SET deleted_at = NULL WHERE id = ?;',
            [expenseId],
          );
          touchedTables.add('expenses');
        }
        await db.customStatement(
          'UPDATE expenses SET deleted_at = NULL WHERE purchase_id = ?;',
          [ticket.id],
        );
        touchedTables.add('expenses');
        if (ticket.parentId != null) {
          await db.customStatement(
            'UPDATE expenses SET deleted_at = NULL WHERE id = ?;',
            [ticket.parentId],
          );
          touchedTables.add('expenses');
        }
      } else if (normalizedTable == 'expenses') {
        final purchaseId = rows.first.readNullable<String>('purchase_id');
        await db.customStatement(
          'UPDATE expenses SET deleted_at = NULL WHERE id = ?;',
          [ticket.id],
        );
        touchedTables.add('expenses');
        if (purchaseId != null) {
          await db.customStatement(
            'UPDATE purchases SET deleted_at = NULL WHERE id = ?;',
            [purchaseId],
          );
          touchedTables.add('purchases');
        }
        await db.customStatement(
          'UPDATE purchases SET deleted_at = NULL WHERE expense_id = ?;',
          [ticket.id],
        );
        touchedTables.add('purchases');
        if (ticket.parentId != null) {
          await db.customStatement(
            'UPDATE purchases SET deleted_at = NULL WHERE id = ?;',
            [ticket.parentId],
          );
          touchedTables.add('purchases');
        }
      } else if (normalizedTable == 'tasks') {
        await db.customStatement(
          'UPDATE tasks SET deleted_at = NULL WHERE id = ?;',
          [ticket.id],
        );
        touchedTables.add('tasks');
      }

      return const Ok<void, Failure>(null);
    });
    if (result.isOk && touchedTables.isNotEmpty) {
      db.notifyUpdates({
        for (final t in touchedTables) TableUpdate(t, kind: UpdateKind.update),
      });
    }
    return result;
  } catch (e) {
    return Err(
      StorageFailure(
        detail: 'Error restoring record: ${ticket.table}.${ticket.id}: $e',
        cause: e,
      ),
    );
  }
}

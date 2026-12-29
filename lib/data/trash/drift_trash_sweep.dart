import 'package:drift/drift.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/core/trash/trash_policy.dart';
import 'package:my_sweet_home/data/database/database.dart';

Future<Result<int, Failure>> sweepExpiredTrash(
  AppDatabase db,
  Clock clock,
  Duration retention,
) async {
  try {
    final touchedTables = <String>{};
    final result = await db.transaction(() async {
      touchedTables.clear();
      final now = clock.nowUtc();
      final expiredPurchases = <String>[];
      final expiredExpenses = <String>[];
      final expiredTasks = <String>[];

      final purchaseRows = await db
          .customSelect(
            'SELECT id, deleted_at FROM purchases WHERE deleted_at IS NOT NULL;',
          )
          .get();
      for (final row in purchaseRows) {
        final dStr = row.read<String>('deleted_at');
        final d = DateTime.tryParse(dStr);
        if (d != null && now.difference(d.toUtc()) >= retention) {
          expiredPurchases.add(row.read<String>('id'));
        }
      }

      final expenseRows = await db
          .customSelect(
            'SELECT id, deleted_at FROM expenses WHERE deleted_at IS NOT NULL;',
          )
          .get();
      for (final row in expenseRows) {
        final dStr = row.read<String>('deleted_at');
        final d = DateTime.tryParse(dStr);
        if (d != null && now.difference(d.toUtc()) >= retention) {
          expiredExpenses.add(row.read<String>('id'));
        }
      }

      final taskRows = await db
          .customSelect(
            'SELECT id, deleted_at FROM tasks WHERE deleted_at IS NOT NULL;',
          )
          .get();
      for (final row in taskRows) {
        final dStr = row.read<String>('deleted_at');
        final d = DateTime.tryParse(dStr);
        if (d != null && now.difference(d.toUtc()) >= retention) {
          expiredTasks.add(row.read<String>('id'));
        }
      }

      final totalCount =
          expiredPurchases.length +
          expiredExpenses.length +
          expiredTasks.length;

      if (totalCount == 0) {
        return const Ok<int, Failure>(0);
      }

      // Disconnect foreign keys before hard deletion
      for (final pId in expiredPurchases) {
        await db.customStatement(
          'UPDATE price_points SET purchase_item_id = NULL WHERE purchase_item_id IN (SELECT id FROM purchase_items WHERE purchase_id = ?);',
          [pId],
        );
        await db.customStatement(
          'UPDATE expenses SET purchase_id = NULL WHERE purchase_id = ?;',
          [pId],
        );
        await db.customStatement(
          'UPDATE purchases SET expense_id = NULL WHERE id = ?;',
          [pId],
        );
        touchedTables.addAll({'price_points', 'purchase_items', 'expenses'});
      }

      for (final eId in expiredExpenses) {
        await db.customStatement(
          'UPDATE purchases SET expense_id = NULL WHERE expense_id = ?;',
          [eId],
        );
        await db.customStatement(
          'UPDATE bill_payments SET expense_id = NULL WHERE expense_id = ?;',
          [eId],
        );
        touchedTables.addAll({'purchases', 'bill_payments'});
      }

      for (final pId in expiredPurchases) {
        await db.customStatement('DELETE FROM purchases WHERE id = ?;', [pId]);
        touchedTables.add('purchases');
      }
      for (final eId in expiredExpenses) {
        await db.customStatement('DELETE FROM expenses WHERE id = ?;', [eId]);
        touchedTables.add('expenses');
      }
      for (final tId in expiredTasks) {
        await db.customStatement('DELETE FROM tasks WHERE id = ?;', [tId]);
        touchedTables.add('tasks');
      }

      return Ok<int, Failure>(totalCount);
    });
    if (result.isOk &&
        (result.valueOrNull ?? 0) > 0 &&
        touchedTables.isNotEmpty) {
      db.notifyUpdates({for (final t in touchedTables) TableUpdate(t)});
    }
    return result;
  } catch (e) {
    return Err(StorageFailure(detail: 'Error sweeping trash: $e', cause: e));
  }
}

import 'package:my_sweet_home/core/diagnostics/diagnostic_log_port.dart';
import 'package:my_sweet_home/core/notifications/notification_scheduler_port.dart';
import 'package:my_sweet_home/core/storage/file_store_port.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/database/database_vault.dart';
import 'package:my_sweet_home/features/backup/domain/wipe_all_data_use_case.dart';

/// SQLite implementation of wipe all data use case (RF-006, RN-233, RN-418, RN-435, CA-3.6, CA-4.10).
class SqliteWipeAllDataUseCase implements WipeAllDataUseCase {
  final AppDatabase db;
  final FileStorePort fileStore;
  final NotificationSchedulerPort? notificationScheduler;
  final DatabaseVaultPort? vault;
  final DiagnosticLogPort? diagnosticLog;
  final Future<void> Function()? onClearSecureStorage;
  final Future<void> Function()? onClearHomeWidgets;

  SqliteWipeAllDataUseCase({
    required this.db,
    required this.fileStore,
    this.notificationScheduler,
    this.vault,
    this.diagnosticLog,
    this.onClearSecureStorage,
    this.onClearHomeWidgets,
  });

  @override
  Future<void> call() async {
    final errors = <Object>[];

    Future<void> runStep(Future<void> Function() action) async {
      try {
        await action();
      } catch (e) {
        errors.add(e);
      }
    }

    // 1. Collect and delete files linked to attachments, receipts, and recipes
    await runStep(() async {
      final attachments = await db.select(db.attachments).get();
      for (final att in attachments) {
        if (att.path.isNotEmpty) {
          await runStep(() => fileStore.delete(att.path));
        }
      }
    });

    await runStep(() async {
      final purchases = await db.select(db.purchases).get();
      for (final p in purchases) {
        final path = p.receiptImagePath;
        if (path != null && path.isNotEmpty) {
          await runStep(() => fileStore.delete(path));
        }
      }
    });

    await runStep(() async {
      final recipes = await db.select(db.recipes).get();
      for (final r in recipes) {
        final path = r.photoPath;
        if (path != null && path.isNotEmpty) {
          await runStep(() => fileStore.delete(path));
        }
      }
    });

    // 2. Delete all rows across all tables without violating FKs
    await runStep(() async {
      await db.customStatement('PRAGMA foreign_keys = OFF;');
      try {
        await db.transaction(() async {
          for (final table in db.allTables.toList().reversed) {
            await db.delete(table).go();
          }
        });
      } finally {
        await db.customStatement('PRAGMA foreign_keys = ON;');
      }
    });

    // 3. Cancel all pending scheduled notifications
    if (notificationScheduler != null) {
      await runStep(() async {
        final pending = await notificationScheduler!.pending();
        for (final item in pending) {
          await runStep(() => notificationScheduler!.cancel(item.id));
        }
      });
    }

    // 4. Clear local diagnostic log (RN-435, CA-4.10)
    if (diagnosticLog != null) {
      await runStep(() => diagnosticLog!.wipe());
    }

    // 5. Clear home screen widget snapshots
    if (onClearHomeWidgets != null) {
      await runStep(onClearHomeWidgets!);
    }

    // 6. Close live database handle before destroying vault files (RN-418, CA-3.6)
    if (vault != null) {
      await runStep(db.close);
      await runStep(() async {
        final destroyRes = await vault!.destroy();
        if (destroyRes.isErr) {
          throw destroyRes.failureOrNull!;
        }
      });
    }

    // 7. Clear remaining secure storage credentials/tokens
    if (onClearSecureStorage != null) {
      await runStep(onClearSecureStorage!);
    }

    if (errors.isNotEmpty) {
      throw StateError('Wipe completed with ${errors.length} error(s).');
    }
  }
}

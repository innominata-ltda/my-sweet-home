import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/notifications/notification_providers.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/sync/domain/derived_data_rebuilder.dart';
import 'package:my_sweet_home/features/backup/data/backup_service_provider.dart';
import 'package:my_sweet_home/features/backup/domain/backup_service.dart';
import 'package:my_sweet_home/features/bills/data/sync/bills_derived_data_rebuilder.dart';
import 'package:my_sweet_home/features/prices/data/sync/prices_derived_data_rebuilder.dart';
import 'package:my_sweet_home/features/sync/domain/ports/household_backup_port.dart';
import 'package:my_sweet_home/features/tasks/data/sync/tasks_derived_data_rebuilder.dart';

/// Builds all feature-level [DerivedDataRebuilder] instances for the app
/// composition root so `features/sync` avoids cross-feature imports.
List<DerivedDataRebuilder> buildAppDerivedDataRebuilders(Ref ref) {
  final db = ref.watch(databaseProvider);
  final clock = ref.watch(clockProvider);
  final scheduler = ref.watch(notificationSchedulerProvider);
  return [
    BillsDerivedDataRebuilder(db: db, scheduler: scheduler, clock: clock),
    PricesDerivedDataRebuilder(db),
    TasksDerivedDataRebuilder(db: db, scheduler: scheduler, clock: clock),
  ];
}

final class _BackupServiceHouseholdBackupAdapter
    implements HouseholdBackupPort {
  const _BackupServiceHouseholdBackupAdapter(this._backupService);

  final BackupService _backupService;

  @override
  Future<Result<void, Failure>> exportBackup() async {
    final result = await _backupService.exportBackup();
    if (result.isErr) {
      return Err(result.failureOrNull!);
    }
    return const Ok(null);
  }
}

/// Builds the [HouseholdBackupPort] backed by [backupServiceProvider].
HouseholdBackupPort buildAppHouseholdBackupPort(Ref ref) {
  return _BackupServiceHouseholdBackupAdapter(ref.watch(backupServiceProvider));
}

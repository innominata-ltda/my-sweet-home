import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_providers.dart';
import 'package:my_sweet_home/app/notifications/notification_providers.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/diagnostics/diagnostic_log_port.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/storage/io_file_store_adapter.dart';
import 'package:my_sweet_home/features/backup/data/sqlite_wipe_all_data_use_case.dart';
import 'package:my_sweet_home/features/backup/domain/wipe_all_data_use_case.dart';

export 'package:my_sweet_home/app/providers.dart' show databaseVaultProvider;

/// Optional provider for [DiagnosticLogPort].
final diagnosticLogProvider = Provider<DiagnosticLogPort?>((ref) => null);

/// Provider for [WipeAllDataUseCase].
final wipeAllDataUseCaseProvider = Provider<WipeAllDataUseCase>((ref) {
  final db = ref.watch(databaseProvider);
  final vault = ref.watch(databaseVaultProvider);
  final diagnosticLog = ref.watch(diagnosticLogProvider);
  final notificationScheduler = ref.watch(notificationSchedulerProvider);
  final secureStorage = ref.watch(secureStorageProvider);
  final widgetPort = ref.watch(homeWidgetPortProvider);

  return SqliteWipeAllDataUseCase(
    db: db,
    fileStore: const IoFileStoreAdapter(),
    notificationScheduler: notificationScheduler,
    vault: vault,
    diagnosticLog: diagnosticLog,
    onClearSecureStorage: secureStorage.deleteAll,
    onClearHomeWidgets: () async {
      for (final kind in HomeWidgetKind.values) {
        await widgetPort.saveWidgetData<String>(kind.storageKey, null);
        await widgetPort.updateWidget(
          androidName: kind.androidProviderName,
          iOSName: kind.iOSKindName,
        );
      }
    },
  );
});

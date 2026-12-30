import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/backup/domain/backup_service.dart';
import 'package:my_sweet_home/features/backup/domain/wipe_all_data_use_case.dart';
import 'package:my_sweet_home/features/backup/presentation/import_backup_controller.dart';
import 'package:my_sweet_home/features/backup/presentation/wipe_all_data_controller.dart';

final class _DelayedWipeUseCase implements WipeAllDataUseCase {
  final Completer<void> completer;
  _DelayedWipeUseCase(this.completer);

  @override
  Future<void> call() => completer.future;
}

final class _DelayedBackupService implements BackupService {
  final Completer<Result<BackupPreview, Failure>> previewCompleter;
  _DelayedBackupService(this.previewCompleter);

  @override
  Future<Result<BackupPreview, Failure>> previewBackup(String jsonContent) =>
      previewCompleter.future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('WipeAllDataController ignores completion after dispose', () async {
    final completer = Completer<void>();
    final controller = WipeAllDataController(
      wipeAllDataUseCase: _DelayedWipeUseCase(completer),
    );
    final future = controller.executeWipe();
    controller.dispose();
    completer.complete();
    await future;
  });

  test('ImportBackupController ignores preview after dispose', () async {
    final completer = Completer<Result<BackupPreview, Failure>>();
    final controller = ImportBackupController(
      backupService: _DelayedBackupService(completer),
    );
    final future = controller.loadPreview('{}');
    controller.dispose();
    completer.complete(const Err(StorageFailure(detail: 'late')));
    await future;
  });
}

library;

import 'package:my_sweet_home/core/result/result.dart';

/// Abstraction port for user's personal cloud storage service (Drive / iCloud).
///
/// **RN-235 / RN-333:** Backup and remote synchronization MUST target the user's
/// own cloud account (Drive/iCloud), never project servers, and strictly with
/// prior opt-in consent (`cloud_backup` or `household_sync_remote`).
abstract interface class CloudStoragePort {
  /// Returns size in bytes of the remote backup file (RN-402).
  Future<Result<int, Failure>> backupSizeBytes({
    required String fileName,
    String? folderId,
  });

  /// Uploads encrypted backup or batch payload to the user's cloud account.
  Future<Result<void, Failure>> uploadBackup({
    required String fileName,
    required String encryptedContent,
    String? folderId,
  });

  /// Downloads encrypted backup payload from the user's cloud account.
  Future<Result<String, Failure>> downloadBackup({
    required String fileName,
    String? folderId,
  });

  /// Lists available file names in user's cloud storage.
  Future<Result<List<String>, Failure>> listBackups({String? folderId});

  /// Ensures the dedicated sync folder exists in cloud storage and returns its ID.
  Future<Result<String, Failure>> ensureSyncFolder();

  /// Shares [folderId] with [email] as a writer so household members can
  /// read and write encrypted `.syncbatch` files in the same shared folder.
  Future<Result<void, Failure>> shareFolderWithEmail({
    required String folderId,
    required String email,
  });

  /// Deletes [fileName] from cloud storage (optionally scoped to [folderId]).
  Future<Result<void, Failure>> deleteBackup({
    required String fileName,
    String? folderId,
  });
}

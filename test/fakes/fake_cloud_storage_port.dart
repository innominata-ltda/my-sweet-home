import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/backup/domain/cloud_storage_port.dart';

/// Deterministic fake of [CloudStoragePort] for unit and widget tests.
class FakeCloudStoragePort implements CloudStoragePort {
  final Map<String, String> remoteFiles = {};
  final Map<String, Map<String, String>> folderFiles = {};
  final Map<String, int> fileSizes = {};
  final Map<String, List<String>> sharedWith = {};
  String defaultSyncFolderId = 'default-sync-folder';
  int uploadCallCount = 0;
  int downloadCallCount = 0;
  int listCallCount = 0;
  int sizeCallCount = 0;
  int deleteCallCount = 0;
  int ensureFolderCallCount = 0;
  int shareCallCount = 0;

  bool shouldFail = false;
  bool shouldFailDelete = false;
  String? failureMessage;

  Map<String, String> _bucket(String? folderId) {
    if (folderId == null || folderId.isEmpty) return remoteFiles;
    return folderFiles.putIfAbsent(folderId, () => {});
  }

  @override
  Future<Result<int, Failure>> backupSizeBytes({
    required String fileName,
    String? folderId,
  }) async {
    sizeCallCount++;
    if (shouldFail) {
      return const Err(NetworkFailure(isOffline: true));
    }
    final files = _bucket(folderId);
    final size = fileSizes[fileName] ?? (files[fileName]?.length ?? 0);
    return Ok(size);
  }

  @override
  Future<Result<void, Failure>> uploadBackup({
    required String fileName,
    required String encryptedContent,
    String? folderId,
  }) async {
    uploadCallCount++;
    if (shouldFail) {
      return const Err(NetworkFailure(isOffline: true));
    }
    _bucket(folderId)[fileName] = encryptedContent;
    return const Ok(null);
  }

  @override
  Future<Result<String, Failure>> downloadBackup({
    required String fileName,
    String? folderId,
  }) async {
    downloadCallCount++;
    if (shouldFail) {
      return const Err(NetworkFailure(isOffline: true));
    }
    final content = _bucket(folderId)[fileName];
    if (content == null) {
      return Err(
        StorageFailure(detail: 'Backup file not found in cloud: $fileName'),
      );
    }
    return Ok(content);
  }

  @override
  Future<Result<List<String>, Failure>> listBackups({String? folderId}) async {
    listCallCount++;
    if (shouldFail) {
      return const Err(NetworkFailure(isOffline: true));
    }
    return Ok(_bucket(folderId).keys.toList());
  }

  @override
  Future<Result<String, Failure>> ensureSyncFolder() async {
    ensureFolderCallCount++;
    if (shouldFail) {
      return const Err(NetworkFailure(isOffline: true));
    }
    return Ok(defaultSyncFolderId);
  }

  @override
  Future<Result<void, Failure>> shareFolderWithEmail({
    required String folderId,
    required String email,
  }) async {
    shareCallCount++;
    if (shouldFail) {
      return const Err(NetworkFailure(isOffline: true));
    }
    sharedWith.putIfAbsent(folderId, () => []).add(email);
    return const Ok(null);
  }

  @override
  Future<Result<void, Failure>> deleteBackup({
    required String fileName,
    String? folderId,
  }) async {
    deleteCallCount++;
    if (shouldFail || shouldFailDelete) {
      return const Err(NetworkFailure(isOffline: true));
    }
    _bucket(folderId).remove(fileName);
    return const Ok(null);
  }

  /// Clears all counters and remote files.
  void reset() {
    remoteFiles.clear();
    folderFiles.clear();
    fileSizes.clear();
    sharedWith.clear();
    uploadCallCount = 0;
    downloadCallCount = 0;
    listCallCount = 0;
    sizeCallCount = 0;
    deleteCallCount = 0;
    ensureFolderCallCount = 0;
    shareCallCount = 0;
    shouldFail = false;
    shouldFailDelete = false;
    failureMessage = null;
  }
}

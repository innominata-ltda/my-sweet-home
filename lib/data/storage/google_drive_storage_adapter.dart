library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/core/storage/cloud_storage_port.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/data/auth/google_auth_session_manager.dart';

/// Implementation of [CloudStoragePort] via Google Drive (ADR-0011, RF-127, RN-235, T-B01).
///
/// Uses a dedicated visible folder in Google Drive ([syncFolderName])
/// with scope `drive.file` to store encrypted backups and sync batches,
/// and securely persists credentials with [FlutterSecureStorage].
class GoogleDriveStorageAdapter implements CloudStoragePort {
  static const String syncFolderName = 'My Sweet Home - Sincronização';
  static const String keyAccessToken = 'google_drive_access_token';
  static const String keyRefreshToken = 'google_drive_refresh_token';
  static const String keyTokenExpiry = 'google_drive_token_expiry';

  final GoogleAuthSessionManager _authSession;
  final drive.DriveApi? _injectedDriveApi;
  final bool interactive;
  drive.DriveApi? _cachedDriveApi;
  String? _cachedFolderId;

  GoogleDriveStorageAdapter({
    GoogleSignIn? googleSignIn,
    drive.DriveApi? driveApi,
    FlutterSecureStorage? secureStorage,
    Clock clock = const SystemClock(),
    String? clientId,
    String? initialFolderId,
    this.interactive = true,
  }) : _injectedDriveApi = driveApi,
       _cachedFolderId = initialFolderId,
       _authSession = GoogleAuthSessionManager(
         scopes: const [drive.DriveApi.driveFileScope],
         tokenKeyPrefix: 'google_drive_',
         googleSignIn: googleSignIn,
         secureStorage: secureStorage,
         clock: clock,
         clientId: clientId,
         permissionFailureBuilder: () =>
             const PermissionFailure(permission: 'google_drive_auth'),
       );

  /// Clock used for token expiration checks.
  Clock get clock => _authSession.clock;

  /// Returns the configured OAuth Client ID.
  String? get clientId => _authSession.clientId;

  /// Stores tokens in [FlutterSecureStorage] without plain text (RN-160, T-B01).
  Future<void> storeTokens({
    required String accessToken,
    String? refreshToken,
    DateTime? expiry,
  }) {
    _cachedDriveApi = null;
    return _authSession.storeTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiry: expiry,
    );
  }

  /// Reads the securely stored access token.
  Future<String?> getStoredAccessToken() => _authSession.getStoredAccessToken();

  /// Reads the securely stored refresh token.
  Future<String?> getStoredRefreshToken() =>
      _authSession.getStoredRefreshToken();

  /// Reads the stored token expiration date.
  Future<DateTime?> getStoredTokenExpiry() =>
      _authSession.getStoredTokenExpiry();

  /// Clears all tokens from secure storage and memory caches (RN-158).
  Future<void> clearTokens() async {
    _cachedDriveApi = null;
    _cachedFolderId = null;
    await _authSession.clearTokens();
  }

  /// Returns the cached [drive.DriveApi] instance, if authenticated.
  drive.DriveApi? get cachedDriveApi => _cachedDriveApi;

  /// Returns the cached visible folder ID, if resolved.
  String? get cachedFolderId => _cachedFolderId;

  Future<drive.DriveApi> _getDriveApi({bool forceRefresh = false}) async {
    if (_injectedDriveApi != null) {
      return _injectedDriveApi;
    }
    if (!forceRefresh &&
        _cachedDriveApi != null &&
        _authSession.hasValidCachedToken) {
      return _cachedDriveApi!;
    }

    _cachedDriveApi = null;
    final authHeaders = await _authSession.getAuthHeaders(
      forceRefresh: forceRefresh,
      interactive: interactive,
    );

    final authClient = GoogleBearerAuthClient(authHeaders);
    _cachedDriveApi = drive.DriveApi(authClient);
    return _cachedDriveApi!;
  }

  Future<String> _getOrCreateSyncFolder(drive.DriveApi api) async {
    if (_cachedFolderId != null) {
      return _cachedFolderId!;
    }

    try {
      final folderList = await api.files.list(
        q: "mimeType = 'application/vnd.google-apps.folder' and name = '$syncFolderName' and trashed = false",
        $fields: 'files(id, name)',
      );

      final files = folderList.files ?? [];
      if (files.isNotEmpty && files.first.id != null) {
        _cachedFolderId = files.first.id;
        return _cachedFolderId!;
      }

      final folderMetadata = drive.File()
        ..name = syncFolderName
        ..mimeType = 'application/vnd.google-apps.folder';
      final createdFolder = await api.files.create(
        folderMetadata,
        $fields: 'id',
      );
      _cachedFolderId = createdFolder.id;
      return _cachedFolderId ?? 'root';
    } catch (_) {
      return 'root';
    }
  }

  Future<Result<T, Failure>> _runWithRetry<T>(
    Future<T> Function(drive.DriveApi api) action, {
    required String failurePrefix,
  }) async {
    try {
      final api = await _getDriveApi();
      final result = await action(api);
      return Ok(result);
    } on drive.DetailedApiRequestError catch (e) {
      if (e.status == 401 || e.status == 403) {
        await clearTokens();
        // If failed with expired/invalid token and not an injected mock, try to refresh silently
        if (_injectedDriveApi == null) {
          try {
            final refreshedApi = await _getDriveApi(forceRefresh: true);
            final result = await action(refreshedApi);
            return Ok(result);
          } catch (_) {}
        }
      }
      return Err(
        StorageFailure(
          detail: 'Google Drive API error (${e.status}): ${e.message}',
          cause: e,
        ),
      );
    } on SocketException {
      return const Err(NetworkFailure(isOffline: true));
    } catch (e) {
      if (e is Failure) {
        return Err(e);
      }
      return Err(StorageFailure(detail: '$failurePrefix: $e', cause: e));
    }
  }

  Future<String> _resolveFolderId(drive.DriveApi api, String? folderId) {
    if (folderId != null && folderId.isNotEmpty) {
      return Future.value(folderId);
    }
    return _getOrCreateSyncFolder(api);
  }

  String _buildFileQuery(String folderId, String fileName) {
    return folderId == 'root'
        ? "name = '$fileName' and trashed = false"
        : "'$folderId' in parents and name = '$fileName' and trashed = false";
  }

  @override
  Future<Result<String, Failure>> ensureSyncFolder() async {
    return _runWithRetry(
      (api) => _getOrCreateSyncFolder(api),
      failurePrefix: 'Failed to ensure sync folder on Google Drive',
    );
  }

  @override
  Future<Result<void, Failure>> shareFolderWithEmail({
    required String folderId,
    required String email,
  }) async {
    return _runWithRetry((api) async {
      final permission = drive.Permission()
        ..type = 'user'
        ..role = 'writer'
        ..emailAddress = email;
      await api.permissions.create(
        permission,
        folderId,
        sendNotificationEmail: false,
      );
    }, failurePrefix: 'Failed to share Google Drive folder');
  }

  @override
  Future<Result<void, Failure>> deleteBackup({
    required String fileName,
    String? folderId,
  }) async {
    return _runWithRetry((api) async {
      final targetFolderId = await _resolveFolderId(api, folderId);
      final query = _buildFileQuery(targetFolderId, fileName);
      final existingList = await api.files.list(
        q: query,
        $fields: 'files(id, name)',
      );
      for (final file in existingList.files ?? const <drive.File>[]) {
        if (file.id != null) {
          await api.files.delete(file.id!);
        }
      }
    }, failurePrefix: 'Failed to delete file on Google Drive');
  }

  @override
  Future<Result<void, Failure>> uploadBackup({
    required String fileName,
    required String encryptedContent,
    String? folderId,
  }) async {
    return _runWithRetry((api) async {
      final targetFolderId = await _resolveFolderId(api, folderId);
      final bytes = utf8.encode(encryptedContent);
      final media = drive.Media(
        Stream.value(bytes),
        bytes.length,
        contentType: 'text/plain',
      );

      final query = _buildFileQuery(targetFolderId, fileName);

      final existingList = await api.files.list(
        q: query,
        $fields: 'files(id, name)',
      );

      final existingFiles = existingList.files ?? [];
      if (existingFiles.isNotEmpty && existingFiles.first.id != null) {
        final fileId = existingFiles.first.id!;
        await api.files.update(drive.File(), fileId, uploadMedia: media);
      } else {
        final newFile = drive.File()
          ..name = fileName
          ..parents = targetFolderId == 'root' ? null : [targetFolderId];
        await api.files.create(newFile, uploadMedia: media);
      }
    }, failurePrefix: 'Failed to upload to Google Drive');
  }

  @override
  Future<Result<String, Failure>> downloadBackup({
    required String fileName,
    String? folderId,
  }) async {
    return _runWithRetry((api) async {
      final targetFolderId = await _resolveFolderId(api, folderId);
      final query = _buildFileQuery(targetFolderId, fileName);

      final existingList = await api.files.list(
        q: query,
        $fields: 'files(id, name)',
      );

      final existingFiles = existingList.files ?? [];
      if (existingFiles.isEmpty || existingFiles.first.id == null) {
        throw StorageFailure(
          detail: 'File not found on Google Drive: $fileName',
        );
      }

      final fileId = existingFiles.first.id!;
      final response = await api.files.get(
        fileId,
        downloadOptions: drive.DownloadOptions.fullMedia,
      );

      if (response is! drive.Media) {
        throw const StorageFailure(
          detail: 'Invalid response from Google Drive when downloading file',
        );
      }

      final media = response;
      final bytes = <int>[];
      await for (final chunk in media.stream) {
        bytes.addAll(chunk);
      }

      return utf8.decode(bytes);
    }, failurePrefix: 'Failed to download from Google Drive');
  }

  @override
  Future<Result<int, Failure>> backupSizeBytes({
    required String fileName,
    String? folderId,
  }) async {
    return _runWithRetry((api) async {
      final targetFolderId = await _resolveFolderId(api, folderId);
      final query = _buildFileQuery(targetFolderId, fileName);

      final fileList = await api.files.list(
        q: query,
        $fields: 'files(id, name, size)',
      );

      final files = fileList.files;
      if (files == null || files.isEmpty) {
        throw StorageFailure(
          detail: 'File not found on Google Drive: $fileName',
        );
      }

      final sizeStr = files.first.size;
      return sizeStr != null ? int.tryParse(sizeStr) ?? 0 : 0;
    }, failurePrefix: 'Failed to query size on Google Drive');
  }

  @override
  Future<Result<List<String>, Failure>> listBackups({String? folderId}) async {
    return _runWithRetry((api) async {
      final targetFolderId = await _resolveFolderId(api, folderId);

      final query = targetFolderId == 'root'
          ? "mimeType != 'application/vnd.google-apps.folder' and trashed = false"
          : "'$targetFolderId' in parents and mimeType != 'application/vnd.google-apps.folder' and trashed = false";

      final fileList = await api.files.list(
        q: query,
        $fields: 'files(id, name)',
      );

      final names = (fileList.files ?? [])
          .map((f) => f.name)
          .whereType<String>()
          .toList();

      return names;
    }, failurePrefix: 'Failed to list files on Google Drive');
  }
}

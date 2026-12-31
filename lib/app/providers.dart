import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/storage/cloud_storage_port.dart';
import 'package:my_sweet_home/core/trash/trash_policy.dart';
import 'package:my_sweet_home/data/trash/drift_trash_policy.dart';
import 'package:my_sweet_home/data/database/adapters/secure_database_key_store.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/database/database_key_store.dart';
import 'package:my_sweet_home/data/database/database_vault.dart';
import 'package:my_sweet_home/data/storage/google_drive_storage_adapter.dart';
import 'package:package_info_plus/package_info_plus.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError();
});

final trashPolicyProvider = Provider<TrashPolicy>((ref) {
  return DriftTrashPolicy(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
  );
});

/// Shared encrypted storage configured to preserve keys on transient errors.
final secureStorageProvider = Provider<FlutterSecureStorage>(
  (ref) =>
      const FlutterSecureStorage(aOptions: AndroidOptions(resetOnError: false)),
);

/// Database encryption key store backed by [secureStorageProvider].
final databaseKeyStoreProvider = Provider<DatabaseKeyStorePort>((ref) {
  return SecureDatabaseKeyStore(storage: ref.watch(secureStorageProvider));
});

/// Shared encrypted database vault instance scoped to the app container.
final databaseVaultProvider = Provider<DatabaseVaultPort>((ref) {
  return DefaultDatabaseVault(keyStore: ref.watch(databaseKeyStoreProvider));
});

final cloudStoragePortProvider = Provider<CloudStoragePort>((ref) {
  return GoogleDriveStorageAdapter(
    secureStorage: ref.watch(secureStorageProvider),
  );
});

/// Non-interactive [CloudStoragePort] for background synchronization.
///
/// Reuses valid cached or persisted tokens and fails with [PermissionFailure]
/// instead of prompting the user when no session is available.
final silentCloudStoragePortProvider = Provider<CloudStoragePort>((ref) {
  return GoogleDriveStorageAdapter(
    secureStorage: ref.watch(secureStorageProvider),
    interactive: false,
  );
});

/// Formats a [PackageInfo] version string, appending `+buildNumber` when present.
String formatAppVersion(PackageInfo info) {
  final version = info.version.trim();
  if (version.isEmpty) return '';
  final build = info.buildNumber.trim();
  return build.isNotEmpty ? '$version+$build' : version;
}

/// Provides the loader function for [PackageInfo.fromPlatform], overridable in tests.
final packageInfoLoaderProvider = Provider<Future<PackageInfo> Function()>(
  (ref) => PackageInfo.fromPlatform,
);

/// Provides the current application version string from platform package info.
///
/// Falls back to an empty string if platform package info is unavailable.
final appVersionProvider = FutureProvider<String>((ref) async {
  try {
    final loadPackageInfo = ref.watch(packageInfoLoaderProvider);
    final info = await loadPackageInfo();
    return formatAppVersion(info);
  } on MissingPluginException {
    return '';
  } catch (_) {
    return '';
  }
});

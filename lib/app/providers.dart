import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/core/id/id_generator.dart';
import 'package:my_sweet_home/core/storage/cloud_storage_port.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/core/trash/trash_policy.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/storage/google_drive_storage_adapter.dart';
import 'package:package_info_plus/package_info_plus.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError();
});

final clockProvider = Provider<Clock>((ref) => const SystemClock());

final idGeneratorProvider = Provider<IdGenerator>(
  (ref) => const UuidV7Generator(),
);

final trashPolicyProvider = Provider<TrashPolicy>((ref) {
  return DriftTrashPolicy(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
  );
});

final cloudStoragePortProvider = Provider<CloudStoragePort>((ref) {
  return GoogleDriveStorageAdapter();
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

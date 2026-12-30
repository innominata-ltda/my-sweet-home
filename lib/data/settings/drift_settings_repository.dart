import 'package:drift/drift.dart';
import 'package:my_sweet_home/core/regionalization/regionalization_models.dart';
import 'package:my_sweet_home/core/settings/settings_repository.dart';
import 'package:my_sweet_home/core/time/clock.dart';
import 'package:my_sweet_home/data/database/database.dart';

/// Implementation of [SettingsRepository] backed by SQLite ([AppDatabase]).
class DriftSettingsRepository implements SettingsRepository {
  final AppDatabase _db;
  final Clock _clock;

  DriftSettingsRepository(this._db, {this._clock = const SystemClock()});

  @override
  Future<bool> isCloudOcrAllowed() async {
    final consent = await (_db.select(
      _db.consents,
    )..where((tbl) => tbl.key.equals('cloud_ocr'))).getSingleOrNull();
    return consent?.granted ?? false;
  }

  Future<void> _setConsent(String key, bool value) async {
    final nowIso = _clock.nowUtc().toIso8601String();
    await _db.transaction(() async {
      if (value) {
        await _db
            .into(_db.consents)
            .insertOnConflictUpdate(
              ConsentsCompanion(
                key: Value(key),
                granted: const Value(true),
                grantedAt: Value(nowIso),
                revokedAt: const Value(null),
              ),
            );
        return;
      }

      final existing = await (_db.select(
        _db.consents,
      )..where((tbl) => tbl.key.equals(key))).getSingleOrNull();
      if (existing != null) {
        await (_db.update(
          _db.consents,
        )..where((tbl) => tbl.key.equals(key))).write(
          ConsentsCompanion(
            granted: const Value(false),
            revokedAt: Value(nowIso),
          ),
        );
      } else {
        await _db
            .into(_db.consents)
            .insert(
              ConsentsCompanion(
                key: Value(key),
                granted: const Value(false),
                grantedAt: const Value(null),
                revokedAt: Value(nowIso),
              ),
            );
      }
    });
  }

  @override
  Future<void> setCloudOcrAllowed(bool value) =>
      _setConsent('cloud_ocr', value);

  @override
  Future<bool> isCloudBackupAllowed() async {
    final consent = await (_db.select(
      _db.consents,
    )..where((tbl) => tbl.key.equals('cloud_backup'))).getSingleOrNull();
    return consent?.granted ?? false;
  }

  @override
  Future<void> setCloudBackupAllowed(bool value) =>
      _setConsent('cloud_backup', value);

  @override
  Future<bool> isDeleteReceiptPhotoEnabled() async {
    final setting =
        await (_db.select(_db.settings)
              ..where((tbl) => tbl.key.equals('delete_receipt_photo')))
            .getSingleOrNull();
    if (setting == null) return true;
    return setting.value.toLowerCase() == 'true';
  }

  @override
  Future<void> setDeleteReceiptPhotoEnabled(bool value) async {
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion(
            key: const Value('delete_receipt_photo'),
            value: Value(value.toString()),
          ),
        );
  }

  @override
  Future<bool> isHideValuesEnabled() async {
    final setting = await (_db.select(
      _db.settings,
    )..where((tbl) => tbl.key.equals('hide_values'))).getSingleOrNull();
    if (setting == null) return false;
    return setting.value.toLowerCase() == 'true';
  }

  @override
  Future<void> setHideValuesEnabled(bool value) async {
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion(
            key: const Value('hide_values'),
            value: Value(value.toString()),
          ),
        );
  }

  @override
  Future<bool> isHouseholdSyncAllowed() async {
    final consent = await (_db.select(
      _db.consents,
    )..where((tbl) => tbl.key.equals('household_sync'))).getSingleOrNull();
    return consent?.granted ?? false;
  }

  @override
  Future<void> setHouseholdSyncAllowed(bool value) =>
      _setConsent('household_sync', value);

  @override
  Future<bool> isHouseholdSyncRemoteAllowed() async {
    final consent =
        await (_db.select(_db.consents)
              ..where((tbl) => tbl.key.equals('household_sync_remote')))
            .getSingleOrNull();
    return consent?.granted ?? false;
  }

  @override
  Future<void> setHouseholdSyncRemoteAllowed(bool value) =>
      _setConsent('household_sync_remote', value);

  @override
  Future<bool> isVisualEffectsEnabled() async {
    final setting =
        await (_db.select(_db.settings)
              ..where((tbl) => tbl.key.equals('visual_effects_enabled')))
            .getSingleOrNull();
    if (setting == null) return true;
    return setting.value.toLowerCase() == 'true';
  }

  @override
  Future<void> setVisualEffectsEnabled(bool value) async {
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion(
            key: const Value('visual_effects_enabled'),
            value: Value(value.toString()),
          ),
        );
  }

  @override
  Future<bool> isOnboardingCompleted() async {
    final setting =
        await (_db.select(_db.settings)
              ..where((tbl) => tbl.key.equals('onboarding_completed')))
            .getSingleOrNull();
    if (setting == null) return false;
    return setting.value.toLowerCase() == 'true';
  }

  @override
  Future<void> setOnboardingCompleted(bool value) async {
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion(
            key: const Value('onboarding_completed'),
            value: Value(value.toString()),
          ),
        );
  }

  @override
  Future<bool> isHouseholdTutorialCompleted() async {
    final setting =
        await (_db.select(_db.settings)
              ..where((tbl) => tbl.key.equals('household_tutorial_completed')))
            .getSingleOrNull();
    if (setting == null) return false;
    return setting.value.toLowerCase() == 'true';
  }

  @override
  Future<void> setHouseholdTutorialCompleted(bool value) async {
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion(
            key: const Value('household_tutorial_completed'),
            value: Value(value.toString()),
          ),
        );
  }

  @override
  Future<String> getAppLocale() async {
    final setting = await (_db.select(
      _db.settings,
    )..where((tbl) => tbl.key.equals('app_locale'))).getSingleOrNull();
    return AppLocaleRegistry.normalizeLocaleId(setting?.value);
  }

  @override
  Future<void> setAppLocale(String localeId) async {
    final normalized = AppLocaleRegistry.normalizeLocaleId(localeId);
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion(
            key: const Value('app_locale'),
            value: Value(normalized),
          ),
        );
  }

  @override
  Future<String> getThemeMode() async {
    final setting = await (_db.select(
      _db.settings,
    )..where((tbl) => tbl.key.equals('app_theme_mode'))).getSingleOrNull();
    return normalizeThemeModeId(setting?.value);
  }

  @override
  Future<void> setThemeMode(String mode) async {
    final normalized = normalizeThemeModeId(mode);
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion(
            key: const Value('app_theme_mode'),
            value: Value(normalized),
          ),
        );
  }

  @override
  Future<String> getReceiptFormat() async {
    final setting = await (_db.select(
      _db.settings,
    )..where((tbl) => tbl.key.equals('receipt_format'))).getSingleOrNull();
    return ReceiptFormatCatalog.normalizeFormatId(setting?.value);
  }

  @override
  Future<void> setReceiptFormat(String formatId) async {
    final normalized = ReceiptFormatCatalog.normalizeFormatId(formatId);
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion(
            key: const Value('receipt_format'),
            value: Value(normalized),
          ),
        );
  }

  @override
  Future<bool> isRetentionNotificationsEnabled() async {
    final setting =
        await (_db.select(_db.settings)..where(
              (tbl) => tbl.key.equals('retention_notifications_enabled'),
            ))
            .getSingleOrNull();
    if (setting == null) return true;
    return setting.value == 'true';
  }

  @override
  Future<void> setRetentionNotificationsEnabled(bool value) async {
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion(
            key: const Value('retention_notifications_enabled'),
            value: Value(value.toString()),
          ),
        );
  }

  @override
  Future<bool> isSyncNotificationsEnabled() async {
    final setting =
        await (_db.select(_db.settings)
              ..where((tbl) => tbl.key.equals('sync_notifications_enabled')))
            .getSingleOrNull();
    if (setting == null) return true;
    return setting.value.toLowerCase() == 'true';
  }

  @override
  Future<void> setSyncNotificationsEnabled(bool value) async {
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion(
            key: const Value('sync_notifications_enabled'),
            value: Value(value.toString()),
          ),
        );
  }

  @override
  Future<DateTime?> getLastAppOpenTimestamp() async {
    final setting =
        await (_db.select(_db.settings)
              ..where((tbl) => tbl.key.equals('last_app_open_timestamp')))
            .getSingleOrNull();
    if (setting == null || setting.value.isEmpty) return null;
    return DateTime.tryParse(setting.value);
  }

  @override
  Future<void> setLastAppOpenTimestamp(DateTime timestamp) async {
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion(
            key: const Value('last_app_open_timestamp'),
            value: Value(timestamp.toIso8601String()),
          ),
        );
  }

  @override
  Future<DateTime?> getCalendarLastSyncAt() async {
    final setting =
        await (_db.select(_db.settings)
              ..where((tbl) => tbl.key.equals('calendar_last_sync_at_utc')))
            .getSingleOrNull();
    if (setting == null || setting.value.isEmpty) return null;
    return DateTime.tryParse(setting.value)?.toUtc();
  }

  @override
  Future<void> setCalendarLastSyncAt(DateTime? timestamp) async {
    if (timestamp == null) {
      await (_db.delete(
        _db.settings,
      )..where((tbl) => tbl.key.equals('calendar_last_sync_at_utc'))).go();
      return;
    }
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion(
            key: const Value('calendar_last_sync_at_utc'),
            value: Value(timestamp.toUtc().toIso8601String()),
          ),
        );
  }

  @override
  Future<String?> getRemoteSyncFolderId() async {
    final setting =
        await (_db.select(_db.settings)..where(
              (tbl) => tbl.key.equals('household_remote_sync_folder_id'),
            ))
            .getSingleOrNull();
    if (setting == null || setting.value.isEmpty) return null;
    return setting.value;
  }

  @override
  Future<void> setRemoteSyncFolderId(String? folderId) async {
    final trimmed = folderId?.trim() ?? '';
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion(
            key: const Value('household_remote_sync_folder_id'),
            value: Value(trimmed),
          ),
        );
  }

  @override
  Future<bool> isMemberAnnounced() async {
    final setting =
        await (_db.select(_db.settings)
              ..where((tbl) => tbl.key.equals('household_member_announced')))
            .getSingleOrNull();
    if (setting == null) return false;
    return setting.value.toLowerCase() == 'true';
  }

  @override
  Future<void> setMemberAnnounced(bool value) async {
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion(
            key: const Value('household_member_announced'),
            value: Value(value.toString()),
          ),
        );
  }
}

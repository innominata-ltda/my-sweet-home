import 'package:my_sweet_home/core/regionalization/regionalization_models.dart';
import 'package:my_sweet_home/core/settings/settings_repository.dart';

/// Deterministic fake of [SettingsRepository] for unit and widget tests.
class FakeSettingsRepository implements SettingsRepository {
  bool cloudOcrAllowed;
  bool deleteReceiptPhotoEnabled;
  bool cloudBackupAllowed;
  bool hideValuesEnabled;
  bool householdSyncAllowed;
  bool householdSyncRemoteAllowed;
  bool visualEffectsEnabled;
  bool onboardingCompleted;
  bool householdTutorialCompleted;
  String appLocale;
  String appThemeMode;
  String receiptFormat;
  bool retentionNotificationsEnabled;
  bool syncNotificationsEnabled;
  DateTime? lastAppOpenTimestamp;
  DateTime? calendarLastSyncAt;
  String? remoteSyncFolderId;
  bool memberAnnounced;

  FakeSettingsRepository({
    this.cloudOcrAllowed = false,
    this.deleteReceiptPhotoEnabled = true,
    this.cloudBackupAllowed = false,
    this.hideValuesEnabled = false,
    this.householdSyncAllowed = false,
    this.householdSyncRemoteAllowed = false,
    this.visualEffectsEnabled = true,
    this.onboardingCompleted = false,
    this.householdTutorialCompleted = false,
    this.appLocale = AppLocaleRegistry.systemLocaleId,
    this.appThemeMode = themeModeSystemId,
    this.receiptFormat = ReceiptFormatCatalog.autoFormatId,
    this.retentionNotificationsEnabled = true,
    this.syncNotificationsEnabled = true,
    this.lastAppOpenTimestamp,
    this.calendarLastSyncAt,
    this.remoteSyncFolderId,
    this.memberAnnounced = false,
  });

  @override
  Future<bool> isCloudOcrAllowed() async => cloudOcrAllowed;

  @override
  Future<void> setCloudOcrAllowed(bool value) async {
    cloudOcrAllowed = value;
  }

  @override
  Future<bool> isDeleteReceiptPhotoEnabled() async => deleteReceiptPhotoEnabled;

  @override
  Future<void> setDeleteReceiptPhotoEnabled(bool value) async {
    deleteReceiptPhotoEnabled = value;
  }

  @override
  Future<bool> isCloudBackupAllowed() async => cloudBackupAllowed;

  @override
  Future<void> setCloudBackupAllowed(bool value) async {
    cloudBackupAllowed = value;
  }

  @override
  Future<bool> isHideValuesEnabled() async => hideValuesEnabled;

  @override
  Future<void> setHideValuesEnabled(bool value) async {
    hideValuesEnabled = value;
  }

  @override
  Future<bool> isHouseholdSyncAllowed() async => householdSyncAllowed;

  @override
  Future<void> setHouseholdSyncAllowed(bool value) async {
    householdSyncAllowed = value;
  }

  @override
  Future<bool> isHouseholdSyncRemoteAllowed() async =>
      householdSyncRemoteAllowed;

  @override
  Future<void> setHouseholdSyncRemoteAllowed(bool value) async {
    householdSyncRemoteAllowed = value;
  }

  @override
  Future<bool> isVisualEffectsEnabled() async => visualEffectsEnabled;

  @override
  Future<void> setVisualEffectsEnabled(bool value) async {
    visualEffectsEnabled = value;
  }

  @override
  Future<bool> isOnboardingCompleted() async => onboardingCompleted;

  @override
  Future<void> setOnboardingCompleted(bool value) async {
    onboardingCompleted = value;
  }

  @override
  Future<bool> isHouseholdTutorialCompleted() async =>
      householdTutorialCompleted;

  @override
  Future<void> setHouseholdTutorialCompleted(bool value) async {
    householdTutorialCompleted = value;
  }

  @override
  Future<String> getAppLocale() async =>
      AppLocaleRegistry.normalizeLocaleId(appLocale);

  @override
  Future<void> setAppLocale(String localeId) async {
    appLocale = AppLocaleRegistry.normalizeLocaleId(localeId);
  }

  @override
  Future<String> getThemeMode() async => normalizeThemeModeId(appThemeMode);

  @override
  Future<void> setThemeMode(String mode) async {
    appThemeMode = normalizeThemeModeId(mode);
  }

  @override
  Future<String> getReceiptFormat() async =>
      ReceiptFormatCatalog.normalizeFormatId(receiptFormat);

  @override
  Future<void> setReceiptFormat(String formatId) async {
    receiptFormat = ReceiptFormatCatalog.normalizeFormatId(formatId);
  }

  @override
  Future<bool> isRetentionNotificationsEnabled() async =>
      retentionNotificationsEnabled;

  @override
  Future<void> setRetentionNotificationsEnabled(bool value) async {
    retentionNotificationsEnabled = value;
  }

  @override
  Future<bool> isSyncNotificationsEnabled() async => syncNotificationsEnabled;

  @override
  Future<void> setSyncNotificationsEnabled(bool value) async {
    syncNotificationsEnabled = value;
  }

  @override
  Future<DateTime?> getLastAppOpenTimestamp() async => lastAppOpenTimestamp;

  @override
  Future<void> setLastAppOpenTimestamp(DateTime timestamp) async {
    lastAppOpenTimestamp = timestamp;
  }

  @override
  Future<DateTime?> getCalendarLastSyncAt() async => calendarLastSyncAt;

  @override
  Future<void> setCalendarLastSyncAt(DateTime? timestamp) async {
    calendarLastSyncAt = timestamp?.toUtc();
  }

  @override
  Future<String?> getRemoteSyncFolderId() async =>
      (remoteSyncFolderId == null || remoteSyncFolderId!.isEmpty)
      ? null
      : remoteSyncFolderId;

  @override
  Future<void> setRemoteSyncFolderId(String? folderId) async {
    final trimmed = folderId?.trim() ?? '';
    remoteSyncFolderId = trimmed.isEmpty ? null : trimmed;
  }

  @override
  Future<bool> isMemberAnnounced() async => memberAnnounced;

  @override
  Future<void> setMemberAnnounced(bool value) async {
    memberAnnounced = value;
  }
}

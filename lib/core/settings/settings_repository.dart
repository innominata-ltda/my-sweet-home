/// Canonical theme mode IDs persisted in settings.
const String themeModeSystemId = 'system';
const String themeModeLightId = 'light';
const String themeModeDarkId = 'dark';

/// Normalizes any stored or user-supplied theme mode ID to a valid value.
String normalizeThemeModeId(String? raw) {
  return switch (raw?.trim().toLowerCase()) {
    themeModeLightId => themeModeLightId,
    themeModeDarkId => themeModeDarkId,
    _ => themeModeSystemId,
  };
}

/// Repository for querying and updating application settings and user consents.
///
/// **Rule REPO-009:** No data leaves the device without explicit per-action consent.
/// Consents are stored with strict offline/denied defaults.
abstract interface class SettingsRepository {
  /// Returns `true` if user granted prior consent in settings
  /// for cloud OCR processing (`cloud_ocr`).
  ///
  /// Default: `false` (offline by default, explicit opt-in required - RN-190).
  Future<bool> isCloudOcrAllowed();

  /// Sets user prior consent state for cloud OCR.
  Future<void> setCloudOcrAllowed(bool value);

  /// Returns `true` if automatic deletion of receipt photo after processing is enabled.
  ///
  /// Default: `true` (enabled by default - RN-202, RF-048, CA-6.1).
  Future<bool> isDeleteReceiptPhotoEnabled();

  /// Sets whether receipt photo must be deleted after processing.
  Future<void> setDeleteReceiptPhotoEnabled(bool value);

  /// Returns `true` if user granted prior consent in settings
  /// for encrypted cloud backup (`cloud_backup`).
  ///
  /// Default: `false` (offline by default, explicit opt-in required - RN-235, REPO-009).
  Future<bool> isCloudBackupAllowed();

  /// Sets user prior consent state for cloud backup.
  Future<void> setCloudBackupAllowed(bool value);

  /// Returns `true` if "hide values" privacy setting is active.
  ///
  /// When active, monetary amounts must be masked on home screen widgets
  /// while app is backgrounded or device is locked (RN-253, CA-3.2).
  ///
  /// Default: `false` (values visible by default).
  Future<bool> isHideValuesEnabled();

  /// Sets whether "hide values" privacy setting is active.
  Future<void> setHideValuesEnabled(bool value);

  /// Returns `true` if user granted consent for local household synchronization (`household_sync`).
  ///
  /// Default: `false` (offline by default, explicit opt-in required - RF-120, REPO-009).
  Future<bool> isHouseholdSyncAllowed();

  /// Sets user consent for local network household synchronization.
  Future<void> setHouseholdSyncAllowed(bool value);

  /// Returns `true` if user granted consent for remote cloud household synchronization (`household_sync_remote`).
  ///
  /// Default: `false` (offline by default, explicit opt-in required - RF-127, REPO-009).
  Future<bool> isHouseholdSyncRemoteAllowed();

  /// Sets user consent for remote cloud household synchronization.
  Future<void> setHouseholdSyncRemoteAllowed(bool value);

  /// Returns `true` if visual effects (particles and animations) are enabled.
  ///
  /// Default: `true` (RF-014).
  Future<bool> isVisualEffectsEnabled();

  /// Sets whether visual effects are enabled.
  Future<void> setVisualEffectsEnabled(bool value);

  /// Returns `true` if initial mascot onboarding has been completed.
  ///
  /// Default: `false` (RF-009).
  Future<bool> isOnboardingCompleted();

  /// Sets whether initial mascot onboarding has been completed.
  Future<void> setOnboardingCompleted(bool value);

  /// Returns `true` if household shared tutorial has been displayed to user.
  ///
  /// Default: `false` (RN-392).
  Future<bool> isHouseholdTutorialCompleted();

  /// Sets whether household shared tutorial has been completed.
  Future<void> setHouseholdTutorialCompleted(bool value);

  /// Returns the preferred app locale ID (`'system'` or a registered locale ID).
  ///
  /// Default: `'system'`.
  Future<String> getAppLocale();

  /// Persists the preferred app locale ID (`'system'` or a registered locale ID).
  Future<void> setAppLocale(String localeId);

  /// Returns the preferred app theme mode (`'system'`, `'light'`, or `'dark'`).
  ///
  /// Default: `'system'`.
  Future<String> getThemeMode();

  /// Persists the preferred app theme mode (`'system'`, `'light'`, or `'dark'`).
  Future<void> setThemeMode(String mode);

  /// Returns the preferred receipt OCR format ID (`'auto'` or a registered format ID).
  ///
  /// Default: `'auto'`.
  Future<String> getReceiptFormat();

  /// Persists the preferred receipt OCR format ID (`'auto'` or a registered format ID).
  Future<void> setReceiptFormat(String formatId);

  /// Returns `true` if Fibonacci retention reminders are enabled.
  ///
  /// Default: `true`.
  Future<bool> isRetentionNotificationsEnabled();

  /// Persists whether Fibonacci retention reminders are enabled.
  Future<void> setRetentionNotificationsEnabled(bool value);

  /// Returns `true` if local notifications for household sync events are enabled.
  ///
  /// Default: `true`.
  Future<bool> isSyncNotificationsEnabled();

  /// Persists whether local notifications for household sync events are enabled.
  Future<void> setSyncNotificationsEnabled(bool value);

  /// Returns the last recorded timestamp when the app was opened or resumed.
  Future<DateTime?> getLastAppOpenTimestamp();

  /// Persists the timestamp when the app was opened or resumed.
  Future<void> setLastAppOpenTimestamp(DateTime timestamp);

  /// Returns the last successful Google Calendar sync timestamp in UTC.
  Future<DateTime?> getCalendarLastSyncAt();

  /// Persists or clears the last successful Google Calendar sync timestamp in UTC.
  Future<void> setCalendarLastSyncAt(DateTime? timestamp);

  /// Returns the shared cloud folder ID used for remote household sync, if set.
  Future<String?> getRemoteSyncFolderId();

  /// Persists or clears the shared cloud folder ID for remote household sync.
  Future<void> setRemoteSyncFolderId(String? folderId);

  /// Returns `true` if the local device has already announced its presence
  /// to other household members via a remote sync batch.
  ///
  /// Default: `false` (reset when creating or joining a household).
  Future<bool> isMemberAnnounced();

  /// Persists whether the local device has announced its presence via remote sync.
  Future<void> setMemberAnnounced(bool value);
}

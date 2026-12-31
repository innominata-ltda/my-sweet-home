import 'package:flutter/material.dart' show ThemeMode;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderException;
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/core/regionalization/regionalization_models.dart';
import 'package:my_sweet_home/data/settings/drift_settings_repository.dart';
import 'package:my_sweet_home/core/settings/settings_repository.dart';

/// Provider for settings and user consents repository.
final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final db = ref.watch(databaseProvider);
  final clock = ref.watch(clockProvider);
  return DriftSettingsRepository(db, clock: clock);
});

bool _isUnconfiguredDatabaseError(Object error) {
  if (error is UnimplementedError) return true;
  if (error is ProviderException) {
    return _isUnconfiguredDatabaseError(error.exception);
  }
  return false;
}

/// Shared persistence lifecycle for settings notifiers.
///
/// Guards against stale initial loads overwriting explicit updates, skips
/// post-dispose state writes, and rolls back + rethrows real persistence
/// failures while tolerating an unconfigured `databaseProvider` in isolated
/// test containers.
mixin _PersistedSettingNotifier<T> on Notifier<T> {
  bool _hasExplicitUpdate = false;
  int _loadGeneration = 0;
  Future<void> _writeTail = Future<void>.value();

  void resetExplicitUpdate() {
    _hasExplicitUpdate = false;
    _loadGeneration++;
  }

  Future<void> loadInitialSetting(
    Future<T> Function(SettingsRepository repo) load,
  ) async {
    final generation = _loadGeneration;
    try {
      final repo = ref.read(settingsRepositoryProvider);
      final value = await load(repo);
      if (!ref.mounted || _hasExplicitUpdate || generation != _loadGeneration) {
        return;
      }
      state = value;
    } catch (e) {
      if (_isUnconfiguredDatabaseError(e)) return;
    }
  }

  Future<void> persistSetting(
    T next,
    Future<void> Function(SettingsRepository repo, T value) save,
  ) async {
    final previous = state;
    _hasExplicitUpdate = true;
    state = next;

    final prevWrite = _writeTail;
    final currentDone = Completer<void>();
    _writeTail = prevWrite.whenComplete(() => currentDone.future);

    await prevWrite;
    try {
      final SettingsRepository repo;
      try {
        repo = ref.read(settingsRepositoryProvider);
      } catch (e) {
        if (_isUnconfiguredDatabaseError(e)) return;
        if (ref.mounted && state == next) state = previous;
        rethrow;
      }

      try {
        await save(repo, next);
      } catch (_) {
        if (ref.mounted && state == next) state = previous;
        rethrow;
      }
    } finally {
      if (!currentDone.isCompleted) {
        currentDone.complete();
      }
    }
  }
}

/// Notifier for visual effects and particles state (RF-014, RNF-001, RNF-002).
class VisualEffectsNotifier extends Notifier<bool>
    with _PersistedSettingNotifier<bool> {
  @override
  bool build() {
    resetExplicitUpdate();
    loadInitialSetting((repo) => repo.isVisualEffectsEnabled());
    return true; // Optimistic initial value
  }

  Future<void> setEnabled(bool enabled) =>
      persistSetting(enabled, (repo, v) => repo.setVisualEffectsEnabled(v));
}

final visualEffectsEnabledProvider =
    NotifierProvider<VisualEffectsNotifier, bool>(VisualEffectsNotifier.new);

/// Notifier for onboarding completion state (RF-009).
class OnboardingCompletedNotifier extends Notifier<bool>
    with _PersistedSettingNotifier<bool> {
  @override
  bool build() {
    resetExplicitUpdate();
    loadInitialSetting((repo) => repo.isOnboardingCompleted());
    return false;
  }

  Future<void> setCompleted(bool completed) =>
      persistSetting(completed, (repo, v) => repo.setOnboardingCompleted(v));
}

final onboardingCompletedProvider =
    NotifierProvider<OnboardingCompletedNotifier, bool>(
      OnboardingCompletedNotifier.new,
    );

/// Notifier for the persisted application UI locale ID.
class AppLocaleNotifier extends Notifier<String>
    with _PersistedSettingNotifier<String> {
  @override
  String build() {
    resetExplicitUpdate();
    loadInitialSetting((repo) => repo.getAppLocale());
    return AppLocaleRegistry.systemLocaleId;
  }

  Future<void> setLocale(String localeId) {
    final normalized = AppLocaleRegistry.normalizeLocaleId(localeId);
    return persistSetting(normalized, (repo, v) => repo.setAppLocale(v));
  }
}

final appLocaleProvider = NotifierProvider<AppLocaleNotifier, String>(
  AppLocaleNotifier.new,
);

/// Notifier for the persisted regional receipt OCR format ID.
class ReceiptFormatNotifier extends Notifier<String>
    with _PersistedSettingNotifier<String> {
  @override
  String build() {
    resetExplicitUpdate();
    loadInitialSetting((repo) => repo.getReceiptFormat());
    return ReceiptFormatCatalog.autoFormatId;
  }

  Future<void> setFormat(String formatId) {
    final normalized = ReceiptFormatCatalog.normalizeFormatId(formatId);
    return persistSetting(normalized, (repo, v) => repo.setReceiptFormat(v));
  }
}

final receiptFormatProvider = NotifierProvider<ReceiptFormatNotifier, String>(
  ReceiptFormatNotifier.new,
);

/// Notifier for hiding monetary values on home screen widgets (RN-253, CA-3.2).
class HideValuesNotifier extends Notifier<bool>
    with _PersistedSettingNotifier<bool> {
  @override
  bool build() {
    resetExplicitUpdate();
    loadInitialSetting((repo) => repo.isHideValuesEnabled());
    return false;
  }

  /// Updates [state] and persists the privacy setting via [SettingsRepository].
  Future<void> setEnabled(bool enabled) =>
      persistSetting(enabled, (repo, v) => repo.setHideValuesEnabled(v));
}

/// Provider exposing whether monetary values are masked on home screen widgets.
final hideValuesEnabledProvider = NotifierProvider<HideValuesNotifier, bool>(
  HideValuesNotifier.new,
);

/// Notifier for household sync local notifications preference.
class SyncNotificationsNotifier extends Notifier<bool>
    with _PersistedSettingNotifier<bool> {
  @override
  bool build() {
    resetExplicitUpdate();
    loadInitialSetting((repo) => repo.isSyncNotificationsEnabled());
    return true;
  }

  /// Updates [state] and persists the preference via [SettingsRepository].
  Future<void> setEnabled(bool enabled) =>
      persistSetting(enabled, (repo, v) => repo.setSyncNotificationsEnabled(v));
}

/// Provider exposing whether household sync local notifications are enabled.
final syncNotificationsEnabledProvider =
    NotifierProvider<SyncNotificationsNotifier, bool>(
      SyncNotificationsNotifier.new,
    );

/// Converts a canonical theme mode ID into a Flutter [ThemeMode].
ThemeMode parseThemeMode(String? raw) {
  return switch (normalizeThemeModeId(raw)) {
    themeModeLightId => ThemeMode.light,
    themeModeDarkId => ThemeMode.dark,
    _ => ThemeMode.system,
  };
}

/// Notifier for the persisted application theme mode ID.
class ThemeModeNotifier extends Notifier<String>
    with _PersistedSettingNotifier<String> {
  @override
  String build() {
    resetExplicitUpdate();
    loadInitialSetting((repo) => repo.getThemeMode());
    return themeModeSystemId;
  }

  /// Updates [state] and persists the normalized theme mode via [SettingsRepository].
  Future<void> setThemeMode(String mode) {
    final normalized = normalizeThemeModeId(mode);
    return persistSetting(normalized, (repo, v) => repo.setThemeMode(v));
  }
}

/// Provider exposing the persisted theme mode ID (`system`, `light`, or `dark`).
final appThemeModeProvider = NotifierProvider<ThemeModeNotifier, String>(
  ThemeModeNotifier.new,
);

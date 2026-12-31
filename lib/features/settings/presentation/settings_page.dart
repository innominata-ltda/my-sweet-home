import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_providers.dart';
import 'package:my_sweet_home/app/notifications/notification_providers.dart';
import 'package:my_sweet_home/core/regionalization/regionalization_models.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/core/settings/settings_repository.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';
import 'package:my_sweet_home/design_system/theme/spacing.dart';
import 'package:my_sweet_home/features/settings/presentation/about_page.dart';

/// Main settings and adjustments screen of My Sweet Home app (SPEC-015, RF-012, RF-014, RN-387..389).
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    this.onAboutTap,
    this.onBackupTap,
    this.onMascotTap,
    this.onTutorialTap,
  });

  /// Optional callback triggered upon tapping "About".
  final VoidCallback? onAboutTap;

  /// Optional callback triggered upon tapping "Backup and Export".
  final VoidCallback? onBackupTap;

  /// Optional callback triggered upon tapping "Customize Momo" (RN-263).
  final VoidCallback? onMascotTap;

  /// Optional callback triggered upon tapping "View tutorial with Momo" (RN-276, CA-009.4).
  final VoidCallback? onTutorialTap;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  ProviderSubscription<bool>? _visualEffectsSub;
  ProviderSubscription<bool>? _hideWidgetValuesSub;
  ProviderSubscription<bool>? _syncNotificationsSub;
  bool _visualEffects = true;
  bool _hideWidgetValues = false;
  bool _deleteReceiptPhoto = true;
  bool _retentionNotifications = true;
  bool _syncNotifications = true;
  String _appLocale = AppLocaleRegistry.systemLocaleId;
  String _appThemeMode = themeModeSystemId;
  String _receiptFormat = ReceiptFormatCatalog.autoFormatId;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _initPreferences();
    }
  }

  @override
  void dispose() {
    _visualEffectsSub?.close();
    _hideWidgetValuesSub?.close();
    _syncNotificationsSub?.close();
    super.dispose();
  }

  void _initPreferences() {
    _loaded = true;
    try {
      final container = ProviderScope.containerOf(context, listen: false);
      _visualEffectsSub = container.listen<bool>(visualEffectsEnabledProvider, (
        prev,
        next,
      ) {
        if (mounted) {
          setState(() => _visualEffects = next);
        }
      });
      _visualEffects = container.read(visualEffectsEnabledProvider);

      _hideWidgetValuesSub = container.listen<bool>(hideValuesEnabledProvider, (
        prev,
        next,
      ) {
        if (mounted) {
          setState(() => _hideWidgetValues = next);
        }
      });
      _hideWidgetValues = container.read(hideValuesEnabledProvider);

      _syncNotificationsSub = container.listen<bool>(
        syncNotificationsEnabledProvider,
        (prev, next) {
          if (mounted) {
            setState(() => _syncNotifications = next);
          }
        },
      );
      _syncNotifications = container.read(syncNotificationsEnabledProvider);

      unawaited(_loadExtraPreferences(container));
    } catch (_) {
      // No ProviderScope found (isolated widget unit tests without Riverpod)
    }
  }

  Future<void> _loadExtraPreferences(ProviderContainer container) async {
    try {
      final repo = container.read(settingsRepositoryProvider);
      final results = await Future.wait<Object>([
        repo.isDeleteReceiptPhotoEnabled(),
        repo.isRetentionNotificationsEnabled(),
        repo.getAppLocale(),
        repo.getThemeMode(),
        repo.getReceiptFormat(),
      ]);
      if (!mounted) return;
      setState(() {
        _deleteReceiptPhoto = results[0] as bool;
        _retentionNotifications = results[1] as bool;
        _appLocale = results[2] as String;
        _appThemeMode = results[3] as String;
        _receiptFormat = results[4] as String;
      });
    } catch (_) {
      // Ignore unavailable/errored preferences without unhandled async rejection.
    }
  }

  Future<void> _runSettingChange({
    required VoidCallback apply,
    required VoidCallback rollback,
    required Future<void> Function(ProviderContainer container) persist,
  }) async {
    setState(apply);
    final ProviderContainer container;
    try {
      container = ProviderScope.containerOf(context, listen: false);
    } on StateError {
      // No ProviderScope found (isolated widget unit tests without Riverpod)
      return;
    }
    try {
      await persist(container);
    } catch (_) {
      if (!mounted) return;
      setState(rollback);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_resolveL10n(context).settingsSaveError)),
      );
    }
  }

  Future<void> _toggleVisualEffects(bool value) async {
    final previous = _visualEffects;
    await _runSettingChange(
      apply: () => _visualEffects = value,
      rollback: () => _visualEffects = previous,
      persist: (container) => container
          .read(visualEffectsEnabledProvider.notifier)
          .setEnabled(value),
    );
  }

  Future<void> _toggleHideWidgetValues(bool value) async {
    final previous = _hideWidgetValues;
    await _runSettingChange(
      apply: () => _hideWidgetValues = value,
      rollback: () => _hideWidgetValues = previous,
      persist: (container) async {
        await container
            .read(hideValuesEnabledProvider.notifier)
            .setEnabled(value);
        unawaited(container.read(homeWidgetSyncCoordinatorProvider).syncAll());
      },
    );
  }

  Future<void> _toggleDeleteReceiptPhoto(bool value) async {
    final previous = _deleteReceiptPhoto;
    await _runSettingChange(
      apply: () => _deleteReceiptPhoto = value,
      rollback: () => _deleteReceiptPhoto = previous,
      persist: (container) => container
          .read(settingsRepositoryProvider)
          .setDeleteReceiptPhotoEnabled(value),
    );
  }

  Future<void> _toggleRetentionNotifications(bool value) async {
    final previous = _retentionNotifications;
    await _runSettingChange(
      apply: () => _retentionNotifications = value,
      rollback: () => _retentionNotifications = previous,
      persist: (container) => container
          .read(retentionNotificationCoordinatorProvider)
          .onSettingChanged(value),
    );
  }

  Future<void> _toggleSyncNotifications(bool value) async {
    final previous = _syncNotifications;
    await _runSettingChange(
      apply: () => _syncNotifications = value,
      rollback: () => _syncNotifications = previous,
      persist: (container) => container
          .read(syncNotificationsEnabledProvider.notifier)
          .setEnabled(value),
    );
  }

  AppLocalizations _resolveL10n(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        lookupAppLocalizations(const Locale('pt'));
  }

  String _localeDisplayName(AppLocalizations l10n, String localeId) {
    if (localeId == AppLocaleRegistry.systemLocaleId) {
      return l10n.settingsLanguageSystem;
    }
    return AppLocaleRegistry.findById(localeId)?.displayName ??
        l10n.settingsLanguageSystem;
  }

  String _receiptFormatDisplayName(AppLocalizations l10n, String formatId) {
    if (formatId == ReceiptFormatCatalog.autoFormatId) {
      return l10n.settingsOcrFormatAuto;
    }
    return ReceiptFormatCatalog.findById(formatId)?.displayName ??
        l10n.settingsOcrFormatAuto;
  }

  Future<void> _showOptionPicker({
    required String title,
    required String currentId,
    required List<({String id, String title, String? subtitle, Key key})>
    options,
    required Future<void> Function(String selectedId) onSelected,
  }) async {
    final chosen = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final option in options)
                ListTile(
                  key: option.key,
                  leading: Icon(
                    option.id == currentId
                        ? AppIcons.radioButtonChecked
                        : AppIcons.radioButtonOff,
                  ),
                  title: Text(option.title),
                  subtitle: option.subtitle != null
                      ? Text(option.subtitle!)
                      : null,
                  onTap: () => Navigator.of(dialogContext).pop(option.id),
                ),
            ],
          ),
        ),
      ),
    );
    if (chosen != null && mounted) {
      await onSelected(chosen);
    }
  }

  String _themeModeDisplayName(AppLocalizations l10n, String modeId) {
    return switch (normalizeThemeModeId(modeId)) {
      themeModeLightId => l10n.settingsThemeModeLight,
      themeModeDarkId => l10n.settingsThemeModeDark,
      _ => l10n.settingsThemeModeSystem,
    };
  }

  Future<void> _selectThemeMode() async {
    final l10n = _resolveL10n(context);
    await _showOptionPicker(
      title: l10n.settingsThemeModeTitle,
      currentId: _appThemeMode,
      options: [
        (
          id: themeModeSystemId,
          title: l10n.settingsThemeModeSystem,
          subtitle: null,
          key: const Key('settings_theme_mode_option_system'),
        ),
        (
          id: themeModeLightId,
          title: l10n.settingsThemeModeLight,
          subtitle: null,
          key: const Key('settings_theme_mode_option_light'),
        ),
        (
          id: themeModeDarkId,
          title: l10n.settingsThemeModeDark,
          subtitle: null,
          key: const Key('settings_theme_mode_option_dark'),
        ),
      ],
      onSelected: (selectedId) async {
        final previous = _appThemeMode;
        await _runSettingChange(
          apply: () => _appThemeMode = selectedId,
          rollback: () => _appThemeMode = previous,
          persist: (container) => container
              .read(appThemeModeProvider.notifier)
              .setThemeMode(selectedId),
        );
      },
    );
  }

  Future<void> _selectAppLocale() async {
    final l10n = _resolveL10n(context);
    await _showOptionPicker(
      title: l10n.settingsLanguageTitle,
      currentId: _appLocale,
      options: [
        (
          id: AppLocaleRegistry.systemLocaleId,
          title: l10n.settingsLanguageSystem,
          subtitle: l10n.settingsLanguageSystemSubtitle,
          key: const Key('settings_locale_option_system'),
        ),
        for (final locale in AppLocaleRegistry.supportedLocales)
          (
            id: locale.id,
            title: locale.displayName,
            subtitle: locale.id,
            key: Key('settings_locale_option_${locale.id}'),
          ),
      ],
      onSelected: (selectedId) async {
        final previous = _appLocale;
        await _runSettingChange(
          apply: () => _appLocale = selectedId,
          rollback: () => _appLocale = previous,
          persist: (container) =>
              container.read(appLocaleProvider.notifier).setLocale(selectedId),
        );
      },
    );
  }

  Future<void> _selectReceiptFormat() async {
    final l10n = _resolveL10n(context);
    await _showOptionPicker(
      title: l10n.settingsOcrFormatTitle,
      currentId: _receiptFormat,
      options: [
        (
          id: ReceiptFormatCatalog.autoFormatId,
          title: l10n.settingsOcrFormatAuto,
          subtitle: l10n.settingsOcrFormatAutoSubtitle,
          key: const Key('settings_receipt_format_option_auto'),
        ),
        for (final format in ReceiptFormatCatalog.descriptors)
          (
            id: format.id,
            title: format.displayName,
            subtitle: format.description,
            key: Key('settings_receipt_format_option_${format.id}'),
          ),
      ],
      onSelected: (selectedId) async {
        final previous = _receiptFormat;
        await _runSettingChange(
          apply: () => _receiptFormat = selectedId,
          rollback: () => _receiptFormat = previous,
          persist: (container) => container
              .read(receiptFormatProvider.notifier)
              .setFormat(selectedId),
        );
      },
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(
        left: Spacing.md,
        right: Spacing.md,
        top: Spacing.lg,
        bottom: Spacing.xs,
      ),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = _resolveL10n(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        children: [
          // ── 1. Appearance and Experience ─────────────────────────────────────
          _buildSectionHeader(context, l10n.settingsSectionAppearance),
          ListTile(
            key: const Key('settings_mascot_tile'),
            leading: const Icon(AppIcons.catPets),
            title: Text(l10n.settingsMascotOption),
            subtitle: Text(l10n.settingsMascotShortSubtitle),
            onTap:
                widget.onMascotTap ??
                () {
                  context.push('/mascot/customize');
                },
          ),
          SwitchListTile(
            key: const Key('settings_visual_effects_switch'),
            secondary: const Icon(AppIcons.taskPreset),
            title: Text(l10n.settingsVisualEffectsTitle),
            subtitle: Text(l10n.settingsVisualEffectsSubtitle),
            value: _visualEffects,
            onChanged: _toggleVisualEffects,
          ),
          SwitchListTile(
            key: const Key('settings_retention_notifications_switch'),
            secondary: const Icon(AppIcons.catPets),
            title: Text(l10n.settingsRetentionNotificationsTitle),
            subtitle: Text(l10n.settingsRetentionNotificationsSubtitle),
            value: _retentionNotifications,
            onChanged: _toggleRetentionNotifications,
          ),
          SwitchListTile(
            key: const Key('settings_sync_notifications_switch'),
            secondary: const Icon(AppIcons.household),
            title: Text(l10n.settingsSyncNotificationsTitle),
            subtitle: Text(l10n.settingsSyncNotificationsSubtitle),
            value: _syncNotifications,
            onChanged: _toggleSyncNotifications,
          ),
          ListTile(
            key: const Key('settings_tutorial_tile'),
            leading: const Icon(AppIcons.help),
            title: Text(l10n.settingsTutorialOption),
            subtitle: Text(l10n.settingsTutorialSubtitle),
            onTap:
                widget.onTutorialTap ??
                () {
                  context.push('/onboarding');
                },
          ),
          ListTile(
            key: const Key('settings_theme_mode_tile'),
            leading: const Icon(AppIcons.qualityDark),
            title: Text(l10n.settingsThemeModeTitle),
            subtitle: Text(_themeModeDisplayName(l10n, _appThemeMode)),
            onTap: _selectThemeMode,
          ),
          ListTile(
            key: const Key('settings_language_tile'),
            leading: const Icon(AppIcons.language),
            title: Text(l10n.settingsLanguageTitle),
            subtitle: Text(_localeDisplayName(l10n, _appLocale)),
            onTap: _selectAppLocale,
          ),
          ListTile(
            key: const Key('settings_receipt_format_tile'),
            leading: const Icon(AppIcons.ocr),
            title: Text(l10n.settingsOcrFormatTitle),
            subtitle: Text(_receiptFormatDisplayName(l10n, _receiptFormat)),
            onTap: _selectReceiptFormat,
          ),

          const Divider(),

          // ── 2. Your Home and Modules ─────────────────────────────────────────
          _buildSectionHeader(context, l10n.settingsSectionModules),
          ListTile(
            key: const Key('settings_household_tile'),
            leading: const Icon(AppIcons.household),
            title: Text(l10n.householdTitle),
            subtitle: Text(l10n.householdSubtitle),
            onTap: () => context.push('/ajustes/casa'),
          ),
          ListTile(
            key: const Key('settings_recipes_tile'),
            leading: const Icon(AppIcons.recipes),
            title: Text(l10n.recipesTitle),
            subtitle: Text(l10n.settingsRecipesSubtitle),
            onTap: () => context.push('/receitas'),
          ),
          ListTile(
            key: const Key('settings_stock_tile'),
            leading: const Icon(AppIcons.stock),
            title: Text(l10n.settingsStockTitle),
            subtitle: Text(l10n.settingsStockSubtitle),
            onTap: () => context.push('/estoque'),
          ),
          ListTile(
            key: const Key('settings_economy_tile'),
            leading: const Icon(AppIcons.economy),
            title: Text(l10n.economyTitle),
            subtitle: Text(l10n.settingsEconomySubtitle),
            onTap: () => context.push('/economia'),
          ),
          ListTile(
            key: const Key('settings_checklist_tile'),
            leading: const Icon(AppIcons.checklist),
            title: Text(l10n.settingsChecklistTitle),
            subtitle: Text(l10n.settingsChecklistSubtitle),
            onTap: () => context.push('/checklist'),
          ),
          ListTile(
            key: const Key('settings_suggestions_tile'),
            leading: const Icon(AppIcons.tasks),
            title: Text(l10n.settingsSuggestionsTitle),
            subtitle: Text(l10n.settingsSuggestionsSubtitle),
            onTap: () => context.push('/tarefas/sugestoes'),
          ),
          ListTile(
            key: const Key('settings_products_tile'),
            leading: const Icon(AppIcons.product),
            title: Text(l10n.settingsProductsTitle),
            subtitle: Text(l10n.settingsProductsSubtitle),
            onTap: () => context.push('/produtos'),
          ),

          const Divider(),

          // ── 3. Privacy, Security and Data ─────────────────────────────────────
          _buildSectionHeader(context, l10n.settingsSectionPrivacy),
          SwitchListTile(
            key: const Key('settings_hide_widget_values_switch'),
            secondary: const Icon(AppIcons.lockBackup),
            title: Text(l10n.settingsHideWidgetValuesTitle),
            subtitle: Text(l10n.settingsHideWidgetValuesSubtitle),
            value: _hideWidgetValues,
            onChanged: _toggleHideWidgetValues,
          ),
          SwitchListTile(
            key: const Key('settings_delete_receipt_photo_switch'),
            secondary: const Icon(AppIcons.delete),
            title: Text(l10n.settingsDeleteReceiptPhotoTitle),
            subtitle: Text(l10n.settingsDeleteReceiptPhotoSubtitle),
            value: _deleteReceiptPhoto,
            onChanged: _toggleDeleteReceiptPhoto,
          ),
          ListTile(
            key: const Key('settings_backup_tile'),
            leading: const Icon(AppIcons.backup),
            title: Text(l10n.backupTitle),
            subtitle: Text(l10n.settingsBackupSubtitle),
            onTap:
                widget.onBackupTap ??
                () {
                  context.push('/settings/backup');
                },
          ),

          const Divider(),

          // ── 4. Ajuda e Sobre ────────────────────────────────────────────────
          _buildSectionHeader(context, l10n.settingsSectionHelp),
          ListTile(
            key: const Key('settings_about_tile'),
            leading: const Icon(AppIcons.about),
            title: Text(l10n.settingsAboutTitle),
            subtitle: Text(l10n.settingsAboutSubtitle),
            onTap:
                widget.onAboutTap ??
                () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const AboutPage()),
                  );
                },
          ),
        ],
      ),
    );
  }
}

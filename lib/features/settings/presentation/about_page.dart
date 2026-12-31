import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/app/update/app_update_providers.dart';
import 'package:my_sweet_home/app/update/update_dialog.dart';
import 'package:my_sweet_home/design_system/components/app_loading.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';
import 'package:my_sweet_home/design_system/theme/spacing.dart';

/// Tela "Sobre o My Sweet Home".
///
/// Displays version information, authorship, link to open-source licenses
/// (fulfilling RF-008 and RN-013) and asset/third-party attributions.
class AboutPage extends ConsumerStatefulWidget {
  const AboutPage({super.key, this.onLicensesTap, this.onAttributionsTap});

  static const appName = 'My Sweet Home';
  static const legalese = 'Feito por Innominata Ltda';
  static const githubRepoUrl =
      'https://github.com/innominata-ltda/my-sweet-home';
  static const wikiUrl = 'https://innominata-ltda.github.io/my-sweet-home/';

  /// Optional callback triggered upon tapping "Open-source licenses".
  ///
  /// Quando nulo, chama [showLicensePage].
  final VoidCallback? onLicensesTap;

  /// Optional callback triggered upon tapping "Attributions".
  ///
  /// When null, navigates to [AttributionsPage].
  final VoidCallback? onAttributionsTap;

  @override
  ConsumerState<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends ConsumerState<AboutPage> {
  bool _checkingUpdates = false;

  Future<void> _handleCheckForUpdates(
    BuildContext context,
    WidgetRef ref,
  ) async {
    if (_checkingUpdates) return;
    setState(() => _checkingUpdates = true);
    try {
      final service = ref.read(appUpdateServiceProvider);
      final result = await service.checkManually();

      if (!context.mounted) return;

      result.fold(
        (info) {
          if (info.updateAvailable) {
            showAppUpdateDialog(
              context: context,
              updateInfo: info,
              service: service,
            );
          } else {
            final l10n =
                Localizations.of<AppLocalizations>(context, AppLocalizations) ??
                lookupAppLocalizations(const Locale('pt'));
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(l10n.aboutUpToDate)));
          }
        },
        (failure) {
          final l10n =
              Localizations.of<AppLocalizations>(context, AppLocalizations) ??
              lookupAppLocalizations(const Locale('pt'));
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(l10n.aboutUpdateCheckFailed)));
        },
      );
    } finally {
      if (mounted) {
        setState(() => _checkingUpdates = false);
      }
    }
  }

  Future<void> _handleOpenExternalUrl(
    BuildContext context,
    WidgetRef ref, {
    required String url,
    required String fallbackMessage,
  }) async {
    final service = ref.read(appUpdateServiceProvider);
    final result = await service.openExternalUrl(url);

    if (!context.mounted) return;

    if (result.isErr) {
      await Clipboard.setData(ClipboardData(text: url));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(fallbackMessage)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n =
        Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        lookupAppLocalizations(const Locale('pt'));
    final theme = Theme.of(context);
    var isPlayStoreInstall = true;
    try {
      isPlayStoreInstall =
          ref.watch(installedFromPlayStoreProvider).asData?.value ?? true;
    } catch (_) {
      // Isolated widget tests without ProviderScope default to enabled
    }
    var appVersion = '';
    try {
      appVersion = ref.watch(appVersionProvider).asData?.value ?? '';
    } catch (_) {
      // Isolated widget tests without ProviderScope fall back to empty version
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.aboutTitle)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: Spacing.md),
        children: [
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: Spacing.md),
                Text(
                  AboutPage.appName,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: Spacing.xs),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.aboutVersionLabel,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      appVersion.isNotEmpty ? appVersion : '—',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Spacing.xs),
                Text(
                  AboutPage.legalese,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: Spacing.lg),
              ],
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(AppIcons.openSource),
            title: Text(l10n.aboutLicensesTitle),
            subtitle: Text(l10n.aboutLicensesSubtitle),
            onTap:
                widget.onLicensesTap ??
                () {
                  showLicensePage(
                    context: context,
                    applicationName: AboutPage.appName,
                    applicationVersion: appVersion.isNotEmpty
                        ? appVersion
                        : null,
                    applicationLegalese: AboutPage.legalese,
                  );
                },
          ),
          ListTile(
            leading: const Icon(AppIcons.info),
            title: Text(l10n.aboutAttributionsTitle),
            subtitle: Text(l10n.aboutAttributionsSubtitle),
            onTap:
                widget.onAttributionsTap ??
                () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AttributionsPage(),
                    ),
                  );
                },
          ),
          ListTile(
            key: const Key('about_github_tile'),
            leading: const Icon(AppIcons.openSource),
            title: Text(l10n.aboutGithubTitle),
            subtitle: const Text('github.com/innominata-ltda/my-sweet-home'),
            onTap: () => _handleOpenExternalUrl(
              context,
              ref,
              url: AboutPage.githubRepoUrl,
              fallbackMessage: l10n.aboutGithubCopied,
            ),
          ),
          ListTile(
            key: const Key('about_wiki_tile'),
            leading: const Icon(AppIcons.info),
            title: Text(l10n.aboutDocsTitle),
            subtitle: const Text('innominata-ltda.github.io/my-sweet-home'),
            onTap: () => _handleOpenExternalUrl(
              context,
              ref,
              url: AboutPage.wikiUrl,
              fallbackMessage: l10n.aboutDocsCopied,
            ),
          ),
          ListTile(
            key: const Key('about_update_tile'),
            enabled: isPlayStoreInstall && !_checkingUpdates,
            leading: const Icon(AppIcons.sync),
            title: Text(l10n.aboutCheckUpdatesTitle),
            subtitle: Text(
              isPlayStoreInstall
                  ? l10n.aboutCheckUpdatesSubtitle
                  : l10n.aboutCheckUpdatesPlayStoreOnly,
            ),
            onTap: isPlayStoreInstall && !_checkingUpdates
                ? () => _handleCheckForUpdates(context, ref)
                : null,
          ),
        ],
      ),
    );
  }
}

/// Screen displaying license attributions from text file.
class AttributionsPage extends StatefulWidget {
  const AttributionsPage({
    super.key,
    this.assetPath = 'assets/licenses/attributions.md',
  });

  /// Asset path containing attributions text.
  final String assetPath;

  @override
  State<AttributionsPage> createState() => _AttributionsPageState();
}

class _AttributionsPageState extends State<AttributionsPage> {
  Future<String>? _attributionsFuture;
  String? _loadedAssetPath;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_attributionsFuture == null || _loadedAssetPath != widget.assetPath) {
      _loadedAssetPath = widget.assetPath;
      _attributionsFuture = DefaultAssetBundle.of(context)
          .loadString(widget.assetPath);
    }
  }

  @override
  void didUpdateWidget(covariant AttributionsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.assetPath != widget.assetPath) {
      _loadedAssetPath = widget.assetPath;
      _attributionsFuture = DefaultAssetBundle.of(context)
          .loadString(widget.assetPath);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n =
        Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        lookupAppLocalizations(const Locale('pt'));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.aboutAttributionsTitle)),
      body: FutureBuilder<String>(
        future: _attributionsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading();
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(Spacing.md),
                child: Text(
                  l10n.aboutAttributionsError(
                    'Não foi possível carregar as atribuições.',
                  ),
                ),
              ),
            );
          }
          final content = snapshot.data ?? '';
          return SingleChildScrollView(
            padding: const EdgeInsets.all(Spacing.md),
            child: Text(content),
          );
        },
      ),
    );
  }
}

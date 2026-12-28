import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_sweet_home/app/app.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/settings/settings_providers.dart';
import 'package:my_sweet_home/core/settings/settings_repository.dart';
import 'package:my_sweet_home/features/settings/presentation/settings_page.dart';

import '../../fakes/fake_settings_repository.dart';

class _FailingThemeModeRepo extends FakeSettingsRepository {
  @override
  Future<void> setThemeMode(String mode) async {
    throw StateError('disk full');
  }
}

Widget _wrap(ProviderContainer container, Widget child) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  group('ThemeMode helpers', () {
    test('normalizeThemeModeId and parseThemeMode handle all values', () {
      expect(normalizeThemeModeId(null), themeModeSystemId);
      expect(normalizeThemeModeId(''), themeModeSystemId);
      expect(normalizeThemeModeId('unknown'), themeModeSystemId);
      expect(normalizeThemeModeId(' LIGHT '), themeModeLightId);
      expect(normalizeThemeModeId('Dark'), themeModeDarkId);

      expect(parseThemeMode('system'), ThemeMode.system);
      expect(parseThemeMode('light'), ThemeMode.light);
      expect(parseThemeMode('dark'), ThemeMode.dark);
      expect(parseThemeMode('invalid'), ThemeMode.system);
    });
  });

  group('appThemeModeProvider', () {
    test('defaults to system and persists updates', () async {
      final repo = FakeSettingsRepository();
      final container = ProviderContainer(
        overrides: [settingsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      expect(container.read(appThemeModeProvider), themeModeSystemId);
      await container
          .read(appThemeModeProvider.notifier)
          .setThemeMode(themeModeDarkId);
      expect(container.read(appThemeModeProvider), themeModeDarkId);
      expect(await repo.getThemeMode(), themeModeDarkId);
    });

    test('rolls back state and rethrows when persistence fails', () async {
      final repo = _FailingThemeModeRepo();
      final container = ProviderContainer(
        overrides: [settingsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      await expectLater(
        container
            .read(appThemeModeProvider.notifier)
            .setThemeMode(themeModeLightId),
        throwsA(isA<StateError>()),
      );
      expect(container.read(appThemeModeProvider), themeModeSystemId);
    });
  });

  group('SettingsPage theme mode selector', () {
    testWidgets('selects Light and persists preference', (tester) async {
      final repo = FakeSettingsRepository();
      final container = ProviderContainer(
        overrides: [settingsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_wrap(container, const SettingsPage()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('settings_theme_mode_tile')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('settings_theme_mode_option_light')),
      );
      await tester.pumpAndSettle();

      expect(await repo.getThemeMode(), themeModeLightId);
      expect(find.text('Light'), findsOneWidget);
    });

    testWidgets('reverts and shows snackbar on save failure', (tester) async {
      final repo = _FailingThemeModeRepo();
      final container = ProviderContainer(
        overrides: [settingsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_wrap(container, const SettingsPage()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('settings_theme_mode_tile')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('settings_theme_mode_option_dark')),
      );
      await tester.pumpAndSettle();

      expect(find.text('System default'), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);
    });
  });

  group('MySweetHomeApp themeMode binding', () {
    testWidgets('updates MaterialApp themeMode from appThemeModeProvider', (
      tester,
    ) async {
      final repo = FakeSettingsRepository();
      final container = ProviderContainer(
        overrides: [settingsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('home')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MySweetHomeApp(router: router),
        ),
      );
      await tester.pumpAndSettle();

      MaterialApp app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.system);

      await container
          .read(appThemeModeProvider.notifier)
          .setThemeMode(themeModeDarkId);
      await tester.pumpAndSettle();

      app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.dark);

      await container
          .read(appThemeModeProvider.notifier)
          .setThemeMode(themeModeLightId);
      await tester.pumpAndSettle();

      app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.light);
    });
  });
}

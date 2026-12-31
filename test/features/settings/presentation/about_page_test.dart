import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/design_system/theme/app_theme.dart';
import 'package:my_sweet_home/features/settings/presentation/about_page.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('formatAppVersion', () {
    test('returns version+buildNumber when buildNumber is non-empty', () {
      final info = PackageInfo(
        appName: 'My Sweet Home',
        packageName: 'com.example.my_sweet_home',
        version: '0.4.2',
        buildNumber: '7',
      );
      expect(formatAppVersion(info), '0.4.2+7');
    });

    test('returns version only when buildNumber is empty', () {
      final info = PackageInfo(
        appName: 'My Sweet Home',
        packageName: 'com.example.my_sweet_home',
        version: '0.4.2',
        buildNumber: '',
      );
      expect(formatAppVersion(info), '0.4.2');
    });

    test('returns empty string when version is empty', () {
      final info = PackageInfo(
        appName: 'My Sweet Home',
        packageName: 'com.example.my_sweet_home',
        version: '   ',
        buildNumber: '7',
      );
      expect(formatAppVersion(info), '');
    });
  });

  group('appVersionProvider', () {
    test('returns formatted version from PackageInfo.fromPlatform', () async {
      PackageInfo.setMockInitialValues(
        appName: 'My Sweet Home',
        packageName: 'com.example.my_sweet_home',
        version: '0.4.2',
        buildNumber: '7',
        buildSignature: '',
      );

      final container = ProviderContainer();
      addTearDown(container.dispose);

      final version = await container.read(appVersionProvider.future);
      expect(version, '0.4.2+7');
    });

    test('falls back to empty string on MissingPluginException', () async {
      final container = ProviderContainer(
        overrides: [
          packageInfoLoaderProvider.overrideWithValue(
            () async => throw MissingPluginException('No implementation found'),
          ),
        ],
      );
      addTearDown(container.dispose);

      final version = await container.read(appVersionProvider.future);
      expect(version, '');
    });

    test('falls back to empty string on unexpected platform error', () async {
      final container = ProviderContainer(
        overrides: [
          packageInfoLoaderProvider.overrideWithValue(
            () async => throw PlatformException(code: 'ERR', message: 'boom'),
          ),
        ],
      );
      addTearDown(container.dispose);

      final version = await container.read(appVersionProvider.future);
      expect(version, '');
    });
  });

  group('AboutPage version display', () {
    testWidgets('displays dynamic version from appVersionProvider', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appVersionProvider.overrideWith((ref) async => '0.4.2+7'),
          ],
          child: MaterialApp(
            locale: const Locale('pt'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: lightTheme(),
            home: const AboutPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('0.4.2+7'), findsOneWidget);
      expect(find.text('0.1.0'), findsNothing);
    });

    testWidgets('degrades gracefully when version is empty or loading', (
      tester,
    ) async {
      final completer = Completer<String>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appVersionProvider.overrideWith((ref) => completer.future),
          ],
          child: MaterialApp(
            locale: const Locale('pt'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: lightTheme(),
            home: const AboutPage(),
          ),
        ),
      );

      expect(find.text('—'), findsOneWidget);
      expect(find.text('0.1.0'), findsNothing);

      completer.complete('');
      await tester.pumpAndSettle();
      expect(find.text('—'), findsOneWidget);
    });

    testWidgets('passes dynamic version to LicensePage', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appVersionProvider.overrideWith((ref) async => '0.4.2+7'),
          ],
          child: MaterialApp(
            locale: const Locale('pt'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: lightTheme(),
            home: const AboutPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Licenças de código aberto'));
      await tester.pumpAndSettle();

      expect(find.byType(LicensePage), findsOneWidget);
      expect(find.text('0.4.2+7'), findsOneWidget);
    });
  });
}

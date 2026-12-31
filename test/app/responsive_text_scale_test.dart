import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/design_system/theme/app_theme.dart';
import 'package:my_sweet_home/features/backup/presentation/backup_menu_page.dart';
import 'package:my_sweet_home/features/bills/presentation/create_bill_dialog.dart';
import 'package:my_sweet_home/features/onboarding/presentation/onboarding_page.dart';
import 'package:my_sweet_home/features/settings/presentation/about_page.dart';
import 'package:my_sweet_home/features/settings/presentation/settings_page.dart';

import '../fakes/fake_settings_repository.dart';

void main() {
  Future<void> pumpScaled(
    WidgetTester tester,
    Widget child, {
    Locale locale = const Locale('pt'),
    bool settle = true,
  }) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final settingsRepo = FakeSettingsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(settingsRepo)],
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: lightTheme(),
          builder: (context, widget) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2.0)),
            child: widget!,
          ),
          home: child,
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  group('360x640 @ textScale 2.0 layout checks', () {
    testWidgets('OnboardingPage renders without overflow', (tester) async {
      await pumpScaled(tester, const OnboardingPage(disableAnimations: true));
      expect(tester.takeException(), isNull);
    });

    testWidgets('CreateBillDialog renders without overflow', (tester) async {
      await pumpScaled(
        tester,
        Scaffold(body: CreateBillDialog(onSave: (_, _, _, _, [_]) {})),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('SettingsPage renders without overflow', (tester) async {
      await pumpScaled(tester, const SettingsPage());
      expect(tester.takeException(), isNull);
    });

    testWidgets('AboutPage renders without overflow', (tester) async {
      await pumpScaled(tester, const AboutPage());
      expect(tester.takeException(), isNull);
    });

    testWidgets('AttributionsPage renders without overflow', (tester) async {
      await pumpScaled(tester, const AttributionsPage(), settle: false);
      expect(tester.takeException(), isNull);
    });

    testWidgets('BackupMenuPage renders without overflow', (tester) async {
      await pumpScaled(tester, const BackupMenuPage());
      expect(tester.takeException(), isNull);
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/features/onboarding/presentation/onboarding_page.dart';

import '../../fakes/fake_settings_repository.dart';

void main() {
  testWidgets(
    'Customize Momo completes onboarding and activates checklist before navigating',
    (tester) async {
      final settingsRepo = FakeSettingsRepository();
      bool? checklistActivated;
      var customizeCalled = false;
      late WidgetRef capturedRef;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsRepositoryProvider.overrideWithValue(settingsRepo),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Consumer(
              builder: (context, ref, _) {
                capturedRef = ref;
                return OnboardingPage(
                  initialStep: 3,
                  disableAnimations: true,
                  onCompleteWithChecklist: (activate) async {
                    checklistActivated = activate;
                  },
                  onCustomize: () {
                    customizeCalled = true;
                  },
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final btn = find.byKey(const Key('onboarding_customize_button'));
      await tester.ensureVisible(btn);
      await tester.pumpAndSettle();
      await tester.tap(btn);
      await tester.pumpAndSettle();

      expect(customizeCalled, isTrue);
      expect(checklistActivated, isNotNull);
      expect(await settingsRepo.isOnboardingCompleted(), isTrue);
      expect(capturedRef.read(onboardingCompletedProvider), isTrue);
    },
  );

  testWidgets('Start button updates onboardingCompletedProvider immediately', (
    tester,
  ) async {
    final settingsRepo = FakeSettingsRepository();
    var completedCalled = false;
    late WidgetRef capturedRef;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(settingsRepo)],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (context, ref, _) {
              capturedRef = ref;
              return OnboardingPage(
                initialStep: 3,
                disableAnimations: true,
                onComplete: () => completedCalled = true,
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('onboarding_start_button')));
    await tester.pumpAndSettle();

    expect(completedCalled, isTrue);
    expect(await settingsRepo.isOnboardingCompleted(), isTrue);
    expect(capturedRef.read(onboardingCompletedProvider), isTrue);
  });
}

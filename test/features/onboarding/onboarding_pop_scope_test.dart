import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/features/onboarding/presentation/onboarding_page.dart';
import 'package:my_sweet_home/features/task_presets/data/task_preset_providers.dart';

import '../../fakes/fake_settings_repository.dart';
import '../../fakes/fake_task_from_preset.dart';
import '../../fakes/fake_task_preset_catalog.dart';

void main() {
  testWidgets('OnboardingPage PopScope steps back instead of popping', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(
            FakeSettingsRepository(),
          ),
          taskPresetCatalogProvider.overrideWithValue(
            FakeTaskPresetCatalog.defaultFixture(),
          ),
          taskFromPresetPortProvider.overrideWithValue(FakeTaskFromPreset()),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const OnboardingPage(initialStep: 1, disableAnimations: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final popScope = tester.widget<PopScope<Object?>>(
      find.byKey(const Key('onboarding_pop_scope')),
    );
    expect(popScope.canPop, isFalse);

    popScope.onPopInvokedWithResult?.call(false, null);
    await tester.pumpAndSettle();

    final updated = tester.widget<PopScope<Object?>>(
      find.byKey(const Key('onboarding_pop_scope')),
    );
    expect(updated.canPop, isTrue);
  });
}

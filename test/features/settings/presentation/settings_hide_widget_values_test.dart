import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_providers.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/design_system/theme/app_theme.dart';
import 'package:my_sweet_home/features/settings/presentation/settings_page.dart';

import '../../../fakes/fake_clock.dart';
import '../../../fakes/fake_home_widget_port.dart';
import '../../../fakes/fake_settings_repository.dart';

class _MonthBalanceTestBuilder implements HomeWidgetSnapshotBuilder {
  @override
  HomeWidgetKind get kind => HomeWidgetKind.monthBalance;

  @override
  Future<Map<String, Object?>?> buildPayload({
    required bool hideValues,
    required DateTime nowUtc,
  }) async => <String, Object?>{
    'amount': HomeWidgetPrivacyMask.formatOrMask(
      r'R$ 1.250,00',
      hideValues: hideValues,
    ),
  };
}

void main() {
  group('SettingsPage hide widget values toggle', () {
    Widget buildSubject({
      required FakeSettingsRepository settingsRepo,
      required FakeHomeWidgetPort widgetPort,
      Locale locale = const Locale('pt', 'BR'),
    }) {
      return ProviderScope(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(settingsRepo),
          homeWidgetPortProvider.overrideWithValue(widgetPort),
          clockProvider.overrideWithValue(
            FakeClock(DateTime.utc(2026, 12, 1, 18, 0)),
          ),
          homeWidgetSnapshotBuildersProvider.overrideWithValue(
            <HomeWidgetSnapshotBuilder>[_MonthBalanceTestBuilder()],
          ),
        ],
        child: MaterialApp(
          theme: lightTheme(),
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SettingsPage(),
        ),
      );
    }

    testWidgets(
      'displays localized copy in PT and EN and reflects initial state',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final repo = FakeSettingsRepository(hideValuesEnabled: true);
        final port = FakeHomeWidgetPort();
        addTearDown(port.dispose);

        await tester.pumpWidget(
          buildSubject(
            settingsRepo: repo,
            widgetPort: port,
            locale: const Locale('en'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Hide values on widgets'), findsOneWidget);
        expect(
          find.text('Mask monetary amounts on home screen widgets'),
          findsOneWidget,
        );
        final switchWidget = tester.widget<SwitchListTile>(
          find.byKey(const Key('settings_hide_widget_values_switch')),
        );
        expect(switchWidget.value, isTrue);

        await tester.pumpWidget(
          buildSubject(
            settingsRepo: repo,
            widgetPort: port,
            locale: const Locale('pt', 'BR'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ocultar valores nos widgets'), findsOneWidget);
        expect(
          find.text('Mascara valores financeiros nos widgets da tela inicial'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'persists toggle and republishes masked and unmasked widget snapshots',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final repo = FakeSettingsRepository(hideValuesEnabled: false);
        final port = FakeHomeWidgetPort();
        addTearDown(port.dispose);

        await tester.pumpWidget(
          buildSubject(settingsRepo: repo, widgetPort: port),
        );
        await tester.pumpAndSettle();

        final switchFinder = find.byKey(
          const Key('settings_hide_widget_values_switch'),
        );
        expect(tester.widget<SwitchListTile>(switchFinder).value, isFalse);

        // Enable privacy masking -> persisted and synced as masked snapshot.
        await tester.tap(switchFinder);
        await tester.pumpAndSettle();

        expect(await repo.isHideValuesEnabled(), isTrue);
        expect(tester.widget<SwitchListTile>(switchFinder).value, isTrue);
        expect(port.updateCallCount, 1);

        final maskedRaw =
            port.data[HomeWidgetKind.monthBalance.storageKey] as String?;
        final maskedSnapshot = HomeWidgetSnapshot.tryFromJsonString(maskedRaw);
        expect(maskedSnapshot, isNotNull);
        expect(maskedSnapshot!.hideValues, isTrue);
        expect(
          maskedSnapshot.payload['amount'],
          HomeWidgetPrivacyMask.maskedValue,
        );
        expect(maskedRaw, isNot(contains('1.250,00')));

        // Disable privacy masking -> persisted and synced as unmasked snapshot.
        await tester.tap(switchFinder);
        await tester.pumpAndSettle();

        expect(await repo.isHideValuesEnabled(), isFalse);
        expect(tester.widget<SwitchListTile>(switchFinder).value, isFalse);
        expect(port.updateCallCount, 2);

        final unmaskedRaw =
            port.data[HomeWidgetKind.monthBalance.storageKey] as String?;
        final unmaskedSnapshot = HomeWidgetSnapshot.tryFromJsonString(
          unmaskedRaw,
        );
        expect(unmaskedSnapshot, isNotNull);
        expect(unmaskedSnapshot!.hideValues, isFalse);
        expect(unmaskedSnapshot.payload['amount'], r'R$ 1.250,00');
      },
    );

    testWidgets('toggles safely in isolation without ProviderScope', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SettingsPage(),
        ),
      );
      await tester.pumpAndSettle();

      final switchFinder = find.byKey(
        const Key('settings_hide_widget_values_switch'),
      );
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();

      expect(tester.widget<SwitchListTile>(switchFinder).value, isTrue);
    });
  });
}

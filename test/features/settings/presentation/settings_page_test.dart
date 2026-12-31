import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/app/settings/settings_providers.dart';
import 'package:my_sweet_home/design_system/theme/app_theme.dart';
import 'package:my_sweet_home/features/mascot/domain/entities/mascot_config.dart';
import 'package:my_sweet_home/features/mascot/presentation/widgets/celebration_overlay.dart';
import 'package:my_sweet_home/features/mascot/presentation/widgets/mascot_widget.dart';
import 'package:my_sweet_home/features/settings/presentation/settings_page.dart';

import '../../../../test/fakes/fake_settings_repository.dart';

void main() {
  group('SPEC-015 / T-04 — Settings, Categorization and Visual Effects (CA-3.1, CA-3.2, CA-3.3, RN-387..389)', () {
    late FakeSettingsRepository fakeSettingsRepo;

    setUp(() {
      fakeSettingsRepo = FakeSettingsRepository();
    });

    Widget buildSubject({GoRouter? router, Widget? child}) {
      return ProviderScope(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(fakeSettingsRepo),
        ],
        child: router != null
            ? MaterialApp.router(
                theme: lightTheme(),
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                supportedLocales: const [Locale('pt', 'BR')],
                routerConfig: router,
              )
            : MaterialApp(
                theme: lightTheme(),
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                supportedLocales: const [Locale('pt', 'BR')],
                home: child ?? const SettingsPage(),
              ),
      );
    }

    testWidgets(
      'CA-3.1: Exibe as 4 seções temáticas e atalhos para todos os módulos',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(buildSubject());
        await tester.pumpAndSettle();

        // 1. Appearance and Experience
        expect(find.text('Aparência e Experiência'), findsOneWidget);
        expect(find.byKey(const Key('settings_mascot_tile')), findsOneWidget);
        expect(
          find.byKey(const Key('settings_visual_effects_switch')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('settings_tutorial_tile')), findsOneWidget);

        // 2. Your Home and Modules
        expect(find.text('Sua Casa e Módulos'), findsOneWidget);
        expect(
          find.byKey(const Key('settings_household_tile')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('settings_recipes_tile')), findsOneWidget);
        expect(find.byKey(const Key('settings_stock_tile')), findsOneWidget);
        expect(find.byKey(const Key('settings_economy_tile')), findsOneWidget);
        expect(
          find.byKey(const Key('settings_checklist_tile')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('settings_suggestions_tile')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('settings_products_tile')), findsOneWidget);

        // 3. Privacy, Security and Data
        expect(find.text('Privacidade, Segurança e Dados'), findsOneWidget);
        expect(
          find.byKey(const Key('settings_hide_values_switch')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('settings_delete_receipt_photo_switch')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('settings_household_sync_remote_switch')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('settings_cloud_backup_switch')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('settings_cloud_ocr_switch')),
          findsNothing,
        );
        expect(find.byKey(const Key('settings_security_tile')), findsNothing);
        expect(find.byKey(const Key('settings_backup_tile')), findsOneWidget);

        // 4. Ajuda e Sobre
        expect(find.text('Ajuda e Sobre'), findsOneWidget);
        expect(find.byKey(const Key('settings_about_tile')), findsOneWidget);
      },
    );

    testWidgets(
      'CA-3.1: Navega para submódulos ao tocar nos atalhos da seção Sua Casa e Módulos',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final routesVisited = <String>[];
        final router = GoRouter(
          initialLocation: '/settings',
          routes: [
            GoRoute(
              path: '/settings',
              builder: (context, state) => const SettingsPage(),
            ),
            GoRoute(
              path: '/receitas',
              builder: (context, state) {
                routesVisited.add('/receitas');
                return const Scaffold(body: Text('Tela Receitas'));
              },
            ),
            GoRoute(
              path: '/estoque',
              builder: (context, state) {
                routesVisited.add('/estoque');
                return const Scaffold(body: Text('Tela Estoque'));
              },
            ),
            GoRoute(
              path: '/economia',
              builder: (context, state) {
                routesVisited.add('/economia');
                return const Scaffold(body: Text('Tela Economia'));
              },
            ),
            GoRoute(
              path: '/checklist',
              builder: (context, state) {
                routesVisited.add('/checklist');
                return const Scaffold(body: Text('Tela Checklist'));
              },
            ),
            GoRoute(
              path: '/tarefas/sugestoes',
              builder: (context, state) {
                routesVisited.add('/tarefas/sugestoes');
                return const Scaffold(body: Text('Tela Sugestoes'));
              },
            ),
          ],
        );

        await tester.pumpWidget(buildSubject(router: router));
        await tester.pumpAndSettle();

        // Clica em Receitas
        final recipesTile = find.byKey(const Key('settings_recipes_tile'));
        await tester.tap(recipesTile);
        await tester.pumpAndSettle();
        expect(routesVisited, contains('/receitas'));

        // Volta para /settings
        router.go('/settings');
        await tester.pumpAndSettle();

        // Clica em Estoque
        final stockTile = find.byKey(const Key('settings_stock_tile'));
        await tester.tap(stockTile);
        await tester.pumpAndSettle();
        expect(routesVisited, contains('/estoque'));

        // Volta e clica em Economia
        router.go('/settings');
        await tester.pumpAndSettle();
        final economyTile = find.byKey(const Key('settings_economy_tile'));
        await tester.tap(economyTile);
        await tester.pumpAndSettle();
        expect(routesVisited, contains('/economia'));

        // Volta e clica em Checklist
        router.go('/settings');
        await tester.pumpAndSettle();
        final checklistTile = find.byKey(const Key('settings_checklist_tile'));
        await tester.tap(checklistTile);
        await tester.pumpAndSettle();
        expect(routesVisited, contains('/checklist'));

        // Back and click Suggestions
        router.go('/settings');
        await tester.pumpAndSettle();
        final suggestionsTile = find.byKey(
          const Key('settings_suggestions_tile'),
        );
        await tester.tap(suggestionsTile);
        await tester.pumpAndSettle();
        expect(routesVisited, contains('/tarefas/sugestoes'));
      },
    );

    testWidgets(
      'CA-3.2: Desativar "Efeitos visuais e partículas" desativa animações em MascotWidget e CelebrationOverlay',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            settingsRepositoryProvider.overrideWithValue(fakeSettingsRepo),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              locale: const Locale('pt'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: SettingsPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final switchFinder = find.byKey(
          const Key('settings_visual_effects_switch'),
        );
        expect(switchFinder, findsOneWidget);

        // Inicialmente true
        expect(await fakeSettingsRepo.isVisualEffectsEnabled(), isTrue);

        // Desativa o switch
        await tester.tap(switchFinder);
        await tester.pumpAndSettle();

        expect(await fakeSettingsRepo.isVisualEffectsEnabled(), isFalse);
        expect(container.read(visualEffectsEnabledProvider), isFalse);

        // Test MascotWidget rendering under visualEffectsEnabled == false
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              locale: const Locale('pt'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: MascotWidget(
                  expression: MascotExpression.happy,
                  animateIdle: true,
                  disableAnimations: false,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final mascotState = tester.state<MascotWidgetState>(
          find.byType(MascotWidget),
        );
        expect(mascotState.isAnimating, isFalse);

        // Testa CelebrationOverlay sob visualEffectsEnabled == false
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              locale: const Locale('pt'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: CelebrationOverlay(disableAnimations: false),
              ),
            ),
          ),
        );
        await tester.pump();

        final celebrationState = tester.state<CelebrationOverlayState>(
          find.byType(CelebrationOverlay),
        );
        expect(celebrationState.animationController.isAnimating, isFalse);
      },
    );

    testWidgets(
      'CA-3.3: Alternar switches de privacidade persiste imediatamente em SettingsRepository',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(buildSubject());
        await tester.pumpAndSettle();

        // Delete receipt photo (default true -> toggle to false)
        final deletePhotoFinder = find.byKey(
          const Key('settings_delete_receipt_photo_switch'),
        );
        await tester.tap(deletePhotoFinder);
        await tester.pumpAndSettle();
        expect(await fakeSettingsRepo.isDeleteReceiptPhotoEnabled(), isFalse);
      },
    );

    testWidgets(
      'Language and receipt format selectors persist selection in SettingsRepository',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(buildSubject());
        await tester.pumpAndSettle();

        // 1. Language selector
        final languageTile = find.byKey(const Key('settings_language_tile'));
        expect(languageTile, findsOneWidget);
        await tester.tap(languageTile);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('settings_locale_option_pt_BR')));
        await tester.pumpAndSettle();
        expect(await fakeSettingsRepo.getAppLocale(), 'pt_BR');
        expect(find.text('Português (Brasil)'), findsOneWidget);

        // 2. Receipt format selector
        final formatTile = find.byKey(
          const Key('settings_receipt_format_tile'),
        );
        expect(formatTile, findsOneWidget);
        await tester.tap(formatTile);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('settings_receipt_format_option_br_nfce')),
        );
        await tester.pumpAndSettle();
        expect(await fakeSettingsRepo.getReceiptFormat(), 'br_nfce');
        expect(
          find.text('Brasil (NFC-e / SAT / Cupom Fiscal)'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Retention notifications switch toggles preference in repository',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(buildSubject());
        await tester.pumpAndSettle();

        final retentionSwitch = find.byKey(
          const Key('settings_retention_notifications_switch'),
        );
        expect(retentionSwitch, findsOneWidget);
        expect(
          await fakeSettingsRepo.isRetentionNotificationsEnabled(),
          isTrue,
        );

        await tester.tap(retentionSwitch);
        await tester.pumpAndSettle();
        expect(
          await fakeSettingsRepo.isRetentionNotificationsEnabled(),
          isFalse,
        );
      },
    );

    testWidgets('Sync notifications switch toggles preference in repository', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildSubject());
      await tester.pumpAndSettle();

      final syncSwitch = find.byKey(
        const Key('settings_sync_notifications_switch'),
      );
      expect(syncSwitch, findsOneWidget);
      expect(await fakeSettingsRepo.isSyncNotificationsEnabled(), isTrue);

      await tester.tap(syncSwitch);
      await tester.pumpAndSettle();
      expect(await fakeSettingsRepo.isSyncNotificationsEnabled(), isFalse);
    });
  });

  group('Settings persistence error rollback', () {
    const ptSaveError =
        'Não foi possível salvar a configuração. Tente novamente.';

    Future<void> pumpErrorPage(
      WidgetTester tester, {
      FakeSettingsRepository? repo,
      List<dynamic> extraOverrides = const [],
      bool withScope = true,
    }) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final app = MaterialApp(
        theme: lightTheme(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('pt', 'BR')],
        home: const SettingsPage(),
      );
      await tester.pumpWidget(
        withScope
            ? ProviderScope(
                overrides: [
                  settingsRepositoryProvider.overrideWithValue(
                    repo ?? FakeSettingsRepository(),
                  ),
                  ...extraOverrides.cast(),
                ],
                child: app,
              )
            : app,
      );
      await tester.pumpAndSettle();
    }

    testWidgets('reverts delete photo and retention switches on repo error', (
      tester,
    ) async {
      await pumpErrorPage(tester, repo: _FailingSettingsRepository());

      final deleteFinder = find.byKey(
        const Key('settings_delete_receipt_photo_switch'),
      );
      await tester.tap(deleteFinder);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(deleteFinder).value, isTrue);
      expect(find.text(ptSaveError), findsOneWidget);

      final retentionFinder = find.byKey(
        const Key('settings_retention_notifications_switch'),
      );
      await tester.tap(retentionFinder);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(retentionFinder).value, isTrue);
      expect(find.text(ptSaveError), findsOneWidget);
    });

    testWidgets('reverts visual effects and hide values on notifier error', (
      tester,
    ) async {
      await pumpErrorPage(
        tester,
        extraOverrides: [
          visualEffectsEnabledProvider.overrideWith(
            _FailingVisualEffectsNotifier.new,
          ),
          hideValuesEnabledProvider.overrideWith(
            _FailingHideValuesNotifier.new,
          ),
        ],
      );

      final fxFinder = find.byKey(const Key('settings_visual_effects_switch'));
      await tester.tap(fxFinder);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(fxFinder).value, isTrue);
      expect(find.text(ptSaveError), findsOneWidget);

      final hideFinder = find.byKey(
        const Key('settings_hide_widget_values_switch'),
      );
      await tester.tap(hideFinder);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(hideFinder).value, isFalse);
      expect(find.text(ptSaveError), findsOneWidget);
    });

    testWidgets('reverts locale and OCR format pickers on notifier error', (
      tester,
    ) async {
      await pumpErrorPage(
        tester,
        extraOverrides: [
          appLocaleProvider.overrideWith(_FailingAppLocaleNotifier.new),
          receiptFormatProvider.overrideWith(_FailingReceiptFormatNotifier.new),
        ],
      );

      await tester.tap(find.byKey(const Key('settings_language_tile')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_locale_option_pt_BR')));
      await tester.pumpAndSettle();
      expect(find.text('Português (Brasil)'), findsNothing);
      expect(find.text(ptSaveError), findsOneWidget);

      await tester.tap(find.byKey(const Key('settings_receipt_format_tile')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('settings_receipt_format_option_br_nfce')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Brasil (NFC-e / SAT / Cupom Fiscal)'), findsNothing);
      expect(find.text(ptSaveError), findsOneWidget);
    });

    testWidgets('ignores missing ProviderScope in isolated widget tests', (
      tester,
    ) async {
      await pumpErrorPage(tester, withScope: false);
      await tester.tap(find.byKey(const Key('settings_visual_effects_switch')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(ptSaveError), findsNothing);
    });

    testWidgets('real notifiers propagate repository failures to snackbar', (
      tester,
    ) async {
      await pumpErrorPage(tester, repo: _FailingSettingsRepository());
      final effects = find.byKey(const Key('settings_visual_effects_switch'));
      expect(tester.widget<SwitchListTile>(effects).value, isTrue);
      await tester.tap(effects);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(effects).value, isTrue);
      expect(find.text(ptSaveError), findsOneWidget);
    });

    testWidgets('sync notifications switch rolls back and shows snackbar', (
      tester,
    ) async {
      await pumpErrorPage(tester, repo: _FailingSettingsRepository());
      final syncSwitch = find.byKey(
        const Key('settings_sync_notifications_switch'),
      );
      expect(tester.widget<SwitchListTile>(syncSwitch).value, isTrue);
      await tester.tap(syncSwitch);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(syncSwitch).value, isTrue);
      expect(find.text(ptSaveError), findsOneWidget);
    });
  });
}

class _FailingSettingsRepository extends FakeSettingsRepository {
  @override
  Future<void> setVisualEffectsEnabled(bool value) async {
    throw Exception('disk full');
  }

  @override
  Future<void> setDeleteReceiptPhotoEnabled(bool value) async {
    throw Exception('disk full');
  }

  @override
  Future<void> setRetentionNotificationsEnabled(bool value) async {
    throw Exception('disk full');
  }

  @override
  Future<void> setSyncNotificationsEnabled(bool value) async {
    throw Exception('disk full');
  }
}

class _FailingVisualEffectsNotifier extends VisualEffectsNotifier {
  @override
  Future<void> setEnabled(bool enabled) async {
    throw Exception('persist failed');
  }
}

class _FailingHideValuesNotifier extends HideValuesNotifier {
  @override
  Future<void> setEnabled(bool enabled) async {
    throw Exception('persist failed');
  }
}

class _FailingAppLocaleNotifier extends AppLocaleNotifier {
  @override
  Future<void> setLocale(String localeId) async {
    throw Exception('persist failed');
  }
}

class _FailingReceiptFormatNotifier extends ReceiptFormatNotifier {
  @override
  Future<void> setFormat(String formatId) async {
    throw Exception('persist failed');
  }
}

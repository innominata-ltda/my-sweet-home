import 'package:drift/drift.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/dashboard_screen.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/app/router.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/design_system/theme/app_theme.dart';
import 'package:my_sweet_home/features/bills/presentation/bills_page_container.dart';
import 'package:my_sweet_home/features/mascot/presentation/pages/mascot_customization_page.dart';
import 'package:my_sweet_home/features/ocr/presentation/ocr_capture_screen.dart';
import 'package:my_sweet_home/features/recipes/presentation/recipe_containers.dart';
import 'package:my_sweet_home/features/sync/presentation/household_screen.dart';

void main() {
  group('HomeWidget deep-link routing in appRouter', () {
    late AppDatabase db;

    setUp(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.memory();
    });

    tearDown(() async {
      await db.close();
    });

    Future<ProviderContainer> pumpRouterWithInitialLocation(
      WidgetTester tester,
      String initialLocation,
    ) async {
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          initialRouteProvider.overrideWithValue(initialLocation),
        ],
      );
      addTearDown(container.dispose);
      final routerSub = container.listen(appRouterProvider, (_, _) {});
      addTearDown(routerSub.close);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: lightTheme(),
            locale: const Locale('pt'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: container.read(appRouterProvider),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets('redirects mshwidget://quick/ocr to /ocr', (tester) async {
      final container = await pumpRouterWithInitialLocation(
        tester,
        'mshwidget://quick/ocr',
      );
      final router = container.read(appRouterProvider);

      expect(router.state.uri.path, '/ocr');
      expect(find.byType(OcrCaptureScreen), findsOneWidget);
    });

    testWidgets('redirects mshwidget://bills to /contas', (tester) async {
      final container = await pumpRouterWithInitialLocation(
        tester,
        'mshwidget://bills',
      );
      final router = container.read(appRouterProvider);

      expect(router.state.uri.path, '/contas');
      expect(find.byType(BillsPageContainer), findsOneWidget);
    });

    testWidgets('redirects mshwidget://recipes/r-123 to /receitas/r-123', (
      tester,
    ) async {
      final container = await pumpRouterWithInitialLocation(
        tester,
        'mshwidget://recipes/r-123',
      );
      final router = container.read(appRouterProvider);

      expect(router.state.uri.path, '/receitas/r-123');
      expect(find.byType(RecipeDetailContainer), findsOneWidget);
    });

    testWidgets('redirects mshwidget://mascot to /mascot/customize', (
      tester,
    ) async {
      final container = await pumpRouterWithInitialLocation(
        tester,
        'mshwidget://mascot',
      );
      final router = container.read(appRouterProvider);

      expect(router.state.uri.path, '/mascot/customize');
      expect(find.byType(MascotCustomizationPage), findsOneWidget);
    });

    testWidgets('falls back safely to / on unknown mshwidget target', (
      tester,
    ) async {
      final container = await pumpRouterWithInitialLocation(
        tester,
        'mshwidget://unknown-target',
      );
      final router = container.read(appRouterProvider);

      expect(router.state.uri.path, '/');
      expect(find.byType(DashboardScreen), findsOneWidget);
    });

    testWidgets('falls back safely to / on mshwidget action URI', (
      tester,
    ) async {
      final container = await pumpRouterWithInitialLocation(
        tester,
        'mshwidget://action/tasks/complete?id=1',
      );
      final router = container.read(appRouterProvider);

      expect(router.state.uri.path, '/');
      expect(find.byType(DashboardScreen), findsOneWidget);
    });

    testWidgets('navigates via router.go on warm-launch mshwidget URI', (
      tester,
    ) async {
      final container = await pumpRouterWithInitialLocation(tester, '/');
      final router = container.read(appRouterProvider);

      expect(find.byType(DashboardScreen), findsOneWidget);

      router.go('mshwidget://bills');
      await tester.pumpAndSettle();

      expect(router.state.uri.path, '/contas');
      expect(router.routeInformationProvider.value.uri.path, '/contas');
      expect(find.byType(BillsPageContainer), findsOneWidget);
    });

    testWidgets(
      'preserves mshsync:// invite redirect behavior without regression',
      (tester) async {
        final container = await pumpRouterWithInitialLocation(
          tester,
          'mshsync://invite?data=abc123',
        );
        final router = container.read(appRouterProvider);

        expect(router.state.uri.path, '/ajustes/casa');
        expect(
          router.state.uri.queryParameters['invite'],
          'mshsync://invite/?data=abc123',
        );
        expect(find.byType(HouseholdScreen), findsOneWidget);
        expect(find.text('mshsync://invite/?data=abc123'), findsOneWidget);
      },
    );
  });
}

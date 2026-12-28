import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/app/widgets/home_modules_hub_sheet.dart';

void main() {
  testWidgets('HomeModulesHubSheet lists modules and navigates on tap', (
    tester,
  ) async {
    String? lastRoute;
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: ElevatedButton(
              onPressed: () => HomeModulesHubSheet.show(context),
              child: const Text('Open Hub'),
            ),
          ),
        ),
        for (final route in [
          '/receitas',
          '/estoque',
          '/produtos',
          '/economia',
          '/checklist',
          '/tarefas/sugestoes',
          '/ajustes/casa',
          '/busca',
        ])
          GoRoute(
            path: route,
            builder: (_, _) {
              lastRoute = route;
              return Scaffold(body: Text('Route $route'));
            },
          ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp.router(
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Hub'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('hub_recipes_tile')), findsOneWidget);
    expect(find.byKey(const Key('hub_stock_tile')), findsOneWidget);
    expect(find.byKey(const Key('hub_products_tile')), findsOneWidget);
    expect(find.byKey(const Key('hub_economy_tile')), findsOneWidget);
    expect(find.byKey(const Key('hub_checklist_tile')), findsOneWidget);
    expect(find.byKey(const Key('hub_suggestions_tile')), findsOneWidget);
    expect(find.byKey(const Key('hub_household_tile')), findsOneWidget);
    expect(find.byKey(const Key('hub_search_tile')), findsOneWidget);

    await tester.tap(find.byKey(const Key('hub_recipes_tile')));
    await tester.pumpAndSettle();
    expect(lastRoute, '/receitas');
  });

  testWidgets('HomeModulesHubSheet triggers customize dashboard callback', (
    tester,
  ) async {
    var customized = false;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => HomeModulesHubSheet.show(
                context,
                onCustomizeDashboard: () => customized = true,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('hub_customize_dashboard_tile')),
      200,
    );
    await tester.tap(find.byKey(const Key('hub_customize_dashboard_tile')));
    await tester.pumpAndSettle();
    expect(customized, isTrue);
  });
}

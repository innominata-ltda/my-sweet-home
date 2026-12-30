import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/app/main_shell_page.dart';
import 'package:my_sweet_home/app/widgets/quick_action_fab.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';

void main() {
  testWidgets('QuickActionFab fades via AnimatedOpacity + IgnorePointer', (
    tester,
  ) async {
    bool isOpen = false;
    final tapped = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: const SizedBox.expand(),
            floatingActionButton: QuickActionFab(
              isOpen: isOpen,
              disableAnimations: false,
              tooltip: 'Open',
              closeTooltip: 'Close',
              onToggle: () => setState(() => isOpen = !isOpen),
              onClose: () => setState(() => isOpen = false),
              actions: [
                QuickActionItem(
                  itemKey: const Key('qa_expense'),
                  icon: AppIcons.expense,
                  label: 'New expense',
                  onPressed: () => tapped.add('expense'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    AnimatedOpacity opacity = tester.widget(find.byType(AnimatedOpacity));
    expect(opacity.opacity, 0.0);
    expect(opacity.duration, const Duration(milliseconds: 180));

    await tester.tap(find.byKey(const Key('home_quick_action_fab')));
    await tester.pumpAndSettle();
    opacity = tester.widget(find.byType(AnimatedOpacity));
    expect(opacity.opacity, 1.0);

    await tester.tap(find.byKey(const Key('qa_expense')));
    await tester.pumpAndSettle();
    expect(tapped, ['expense']);
    expect(isOpen, isFalse);
  });

  testWidgets('MainShellPage scrim tap and Back press close speed dial', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        ShellRoute(
          builder: (context, state, child) => MainShellPage(child: child),
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) => const Center(child: Text('Home')),
            ),
            GoRoute(
              path: '/listas',
              builder: (_, _) => const Center(child: Text('Lists')),
            ),
          ],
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

    // Open speed dial and dismiss via scrim tap
    await tester.tap(find.byKey(const Key('home_quick_action_fab')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home_quick_action_scrim')), findsOneWidget);

    await tester.tap(find.byKey(const Key('home_quick_action_scrim')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home_quick_action_scrim')), findsNothing);
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Home'),
      ),
      findsOneWidget,
    );

    // Open speed dial and dismiss via system Back (PopScope)
    await tester.tap(find.byKey(const Key('home_quick_action_fab')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home_quick_action_scrim')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home_quick_action_scrim')), findsNothing);
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Home'),
      ),
      findsOneWidget,
    );
  });
}

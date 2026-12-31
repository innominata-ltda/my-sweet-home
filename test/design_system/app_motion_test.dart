import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_sweet_home/app/motion/gentle_page.dart';
import 'package:my_sweet_home/design_system/components/app_loading.dart';
import 'package:my_sweet_home/design_system/theme/app_motion.dart';

void main() {
  test('AppMotion exposes ordered positive durations and curves', () {
    expect(AppMotion.fast.inMilliseconds, greaterThan(0));
    expect(AppMotion.fast < AppMotion.normal, isTrue);
    expect(AppMotion.normal < AppMotion.gentle, isTrue);
    expect(AppMotion.gentle < AppMotion.pulse, isTrue);
    expect(AppMotion.soft, isA<Curve>());
    expect(AppMotion.bouncy, isA<Curve>());
    expect(AppMotion.standard, isA<Curve>());
  });

  testWidgets('AppLoading stays static when disableAnimations is true', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(body: AppLoading.box(width: 100, height: 16)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.descendant(
        of: find.byType(AppLoading),
        matching: find.byType(FadeTransition),
      ),
      findsNothing,
    );
  });

  testWidgets('AppLoading pulses softly when animations are enabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: false),
          child: Scaffold(body: AppLoading.box(width: 100, height: 16)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.descendant(
        of: find.byType(AppLoading),
        matching: find.byType(FadeTransition),
      ),
      findsOneWidget,
    );
  });

  testWidgets('buildGentleFadePage collapses duration with reduced motion', (
    tester,
  ) async {
    late CustomTransitionPage<void> page;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          pageBuilder: (context, state) {
            page = buildGentleFadePage(
              context: context,
              state: state,
              child: const Scaffold(body: Text('Home')),
            );
            return page;
          },
        ),
      ],
    );
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    expect(page.transitionDuration, Duration.zero);
    expect(page.reverseTransitionDuration, Duration.zero);
  });
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/design_system/theme/app_semantic_colors.dart';
import 'package:my_sweet_home/design_system/theme/app_theme.dart';

double _contrastRatio(Color foreground, Color background) {
  final l1 = foreground.computeLuminance();
  final l2 = background.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('AppSemanticColors', () {
    test('light palette pairs satisfy WCAG AA contrast (>= 4.5:1)', () {
      const s = AppSemanticColors.light;
      expect(_contrastRatio(s.onSuccess, s.success), greaterThanOrEqualTo(4.5));
      expect(
        _contrastRatio(s.onSuccessContainer, s.successContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(_contrastRatio(s.onWarning, s.warning), greaterThanOrEqualTo(4.5));
      expect(
        _contrastRatio(s.onWarningContainer, s.warningContainer),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('dark palette pairs satisfy WCAG AA contrast (>= 4.5:1)', () {
      const s = AppSemanticColors.dark;
      expect(_contrastRatio(s.onSuccess, s.success), greaterThanOrEqualTo(4.5));
      expect(
        _contrastRatio(s.onSuccessContainer, s.successContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(_contrastRatio(s.onWarning, s.warning), greaterThanOrEqualTo(4.5));
      expect(
        _contrastRatio(s.onWarningContainer, s.warningContainer),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('copyWith and lerp behave correctly', () {
      const a = AppSemanticColors.light;
      const b = AppSemanticColors.dark;
      final copied = a.copyWith(success: Colors.teal);
      expect(copied.success, Colors.teal);
      expect(copied.warning, a.warning);
      expect(a.lerp(null, 0.5), same(a));
      final mid = a.lerp(b, 0.5);
      expect(mid.success, Color.lerp(a.success, b.success, 0.5));
      expect(
        mid.warningContainer,
        Color.lerp(a.warningContainer, b.warningContainer, 0.5),
      );
    });

    testWidgets('registered in lightTheme/darkTheme and falls back safely', (
      tester,
    ) async {
      late AppSemanticColors lightFound;
      late AppSemanticColors darkFound;
      late AppSemanticColors fallbackFound;

      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme(),
          home: Builder(
            builder: (context) {
              lightFound = context.semanticColors;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(lightFound, same(AppSemanticColors.light));

      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('dark'),
          theme: darkTheme(),
          home: Builder(
            builder: (context) {
              darkFound = context.semanticColors;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(darkFound, same(AppSemanticColors.dark));

      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('fallback'),
          theme: ThemeData.dark(useMaterial3: true),
          home: Builder(
            builder: (context) {
              fallbackFound = AppSemanticColors.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(fallbackFound, same(AppSemanticColors.dark));
    });
  });
}

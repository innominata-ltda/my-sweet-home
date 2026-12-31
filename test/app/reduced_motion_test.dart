import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/motion/reduced_motion.dart';

void main() {
  Future<bool> eval(
    WidgetTester tester, {
    required bool osDisableAnimations,
    bool? disableAnimationsOverride,
    bool visualEffectsEnabled = true,
  }) async {
    late bool result;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(disableAnimations: osDisableAnimations),
        child: Builder(
          builder: (context) {
            result = shouldReduceMotion(
              context,
              disableAnimationsOverride: disableAnimationsOverride,
              visualEffectsEnabled: visualEffectsEnabled,
            );
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    return result;
  }

  group('shouldReduceMotion', () {
    testWidgets('returns false when all preferences allow motion', (
      tester,
    ) async {
      final result = await eval(
        tester,
        osDisableAnimations: false,
        visualEffectsEnabled: true,
      );
      expect(result, isFalse);
    });

    testWidgets('returns true when OS disableAnimations is true', (
      tester,
    ) async {
      final result = await eval(
        tester,
        osDisableAnimations: true,
        disableAnimationsOverride: false,
        visualEffectsEnabled: true,
      );
      expect(result, isTrue);
    });

    testWidgets('returns true when visualEffectsEnabled is false', (
      tester,
    ) async {
      final result = await eval(
        tester,
        osDisableAnimations: false,
        disableAnimationsOverride: false,
        visualEffectsEnabled: false,
      );
      expect(result, isTrue);
    });

    testWidgets('returns true when disableAnimationsOverride is true', (
      tester,
    ) async {
      final result = await eval(
        tester,
        osDisableAnimations: false,
        disableAnimationsOverride: true,
        visualEffectsEnabled: true,
      );
      expect(result, isTrue);
    });
  });
}

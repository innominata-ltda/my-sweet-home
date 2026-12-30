import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/features/mascot/data/mascot_repository_provider.dart';
import 'package:my_sweet_home/features/mascot/domain/entities/mascot_config.dart';
import 'package:my_sweet_home/features/mascot/presentation/widgets/mascot_widget.dart';

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  test('mascotAssetResolverProvider returns false when assets are absent from manifest', () {
    final container = ProviderContainer(
      overrides: [
        mascotKnownAssetsProvider.overrideWith((ref) async => const <String>{}),
      ],
    );
    addTearDown(container.dispose);

    final resolver = container.read(mascotAssetResolverProvider);
    expect(
      resolver.hasExpressionAsset(MascotAnimal.cat, MascotExpression.happy),
      isFalse,
    );
    expect(resolver.hasAnimationAsset('celebrate'), isFalse);
  });

  testWidgets(
    'MascotPlaceholder meets WCAG AA contrast in light and dark themes',
    (tester) async {
      final config = MascotConfig(
        name: 'Momo',
        animal: MascotAnimal.cat,
        palette: MascotPalette.values.first,
        accessory: MascotAccessory.scarf,
      );

      for (final brightness in [Brightness.light, Brightness.dark]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Scaffold(
              body: Center(
                child: MascotPlaceholder(
                  config: config,
                  expression: MascotExpression.happy,
                  width: 96,
                  height: 96,
                ),
              ),
            ),
          ),
        );

        final container = tester.widget<Container>(
          find.byType(Container).first,
        );
        final decoration = container.decoration! as BoxDecoration;
        final bg = decoration.color!;
        final icon = tester.widget<Icon>(find.byType(Icon));
        final fg = icon.color!;

        expect(_contrastRatio(fg, bg), greaterThanOrEqualTo(4.5));
        expect(
          find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.label == 'Momo (cat, happy)',
          ),
          findsOneWidget,
        );
      }
    },
  );
}

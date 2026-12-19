import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_theme.dart';
import 'package:my_sweet_home/design_system/theme/app_palette.dart';

void main() {
  group('HomeWidgetTheme', () {
    test('serializes light and dark ARGB tokens matching AppPalette', () {
      for (final palette in AppPalette.mascotPalettes) {
        final theme = HomeWidgetTheme.fromPalette(palette);
        final decoded =
            jsonDecode(theme.toJsonString()) as Map<String, Object?>;

        expect(decoded['schemaVersion'], HomeWidgetTheme.currentSchemaVersion);
        expect(decoded['paletteId'], palette.id);

        final parsed = HomeWidgetTheme.tryFromJsonString(theme.toJsonString());
        expect(parsed, isNotNull);
        expect(parsed!.paletteId, palette.id);
        expect(parsed.light.surface, palette.lightScheme.surface.toARGB32());
        expect(parsed.light.primary, palette.lightScheme.primary.toARGB32());
        expect(
          parsed.light.primaryContainer,
          palette.lightScheme.primaryContainer.toARGB32(),
        );
        expect(
          parsed.light.onPrimaryContainer,
          palette.lightScheme.onPrimaryContainer.toARGB32(),
        );
        expect(
          parsed.light.textPrimary,
          palette.lightScheme.onSurface.toARGB32(),
        );
        expect(
          parsed.light.textSecondary,
          palette.lightScheme.onSurfaceVariant.toARGB32(),
        );
        expect(parsed.dark.surface, palette.darkScheme.surface.toARGB32());
        expect(parsed.dark.surface, isNot(0xFF000000));
        expect(parsed.dark.primary, palette.darkScheme.primary.toARGB32());
        expect(
          parsed.dark.border,
          palette.darkScheme.outlineVariant.toARGB32(),
        );
      }
    });

    test('returns null for missing, malformed, or unsupported JSON', () {
      expect(HomeWidgetTheme.tryFromJsonString(null), isNull);
      expect(HomeWidgetTheme.tryFromJsonString(''), isNull);
      expect(HomeWidgetTheme.tryFromJsonString('{bad json'), isNull);
      expect(HomeWidgetTheme.tryFromJsonString('[]'), isNull);
      expect(
        HomeWidgetTheme.tryFromJsonString(
          jsonEncode(<String, Object?>{
            'schemaVersion': 99,
            'paletteId': 'rose',
            'light': <String, Object?>{},
            'dark': <String, Object?>{},
          }),
        ),
        isNull,
      );
      expect(
        HomeWidgetTheme.tryFromJsonString(
          jsonEncode(<String, Object?>{
            'schemaVersion': 1,
            'paletteId': '',
            'light': <String, Object?>{},
            'dark': <String, Object?>{},
          }),
        ),
        isNull,
      );
      final valid = HomeWidgetTheme.fromPalette(AppPalette.rose).toJson();
      (valid['light']! as Map<String, Object?>).remove('primary');
      expect(HomeWidgetTheme.tryFromJsonString(jsonEncode(valid)), isNull);
    });
  });
}

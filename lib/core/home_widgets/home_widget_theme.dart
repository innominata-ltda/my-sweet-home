import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:my_sweet_home/design_system/theme/app_palette.dart';

/// Resolved ARGB color tokens for a single widget brightness mode.
final class HomeWidgetThemeColors {
  /// Creates a token set using 32-bit ARGB integers.
  const HomeWidgetThemeColors({
    required this.surface,
    required this.surfaceVariant,
    required this.border,
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.textPrimary,
    required this.textSecondary,
  });

  /// Derives widget theme tokens from a Material 3 [ColorScheme].
  factory HomeWidgetThemeColors.fromColorScheme(ColorScheme scheme) {
    return HomeWidgetThemeColors(
      surface: scheme.surface.toARGB32(),
      surfaceVariant: scheme.surfaceContainerHighest.toARGB32(),
      border: scheme.outlineVariant.toARGB32(),
      primary: scheme.primary.toARGB32(),
      onPrimary: scheme.onPrimary.toARGB32(),
      primaryContainer: scheme.primaryContainer.toARGB32(),
      onPrimaryContainer: scheme.onPrimaryContainer.toARGB32(),
      textPrimary: scheme.onSurface.toARGB32(),
      textSecondary: scheme.onSurfaceVariant.toARGB32(),
    );
  }

  final int surface;
  final int surfaceVariant;
  final int border;
  final int primary;
  final int onPrimary;
  final int primaryContainer;
  final int onPrimaryContainer;
  final int textPrimary;
  final int textSecondary;

  /// Serializes all color tokens as JSON integer values.
  Map<String, Object?> toJson() => <String, Object?>{
    'surface': surface,
    'surfaceVariant': surfaceVariant,
    'border': border,
    'primary': primary,
    'onPrimary': onPrimary,
    'primaryContainer': primaryContainer,
    'onPrimaryContainer': onPrimaryContainer,
    'textPrimary': textPrimary,
    'textSecondary': textSecondary,
  };

  /// Parses a token map, returning `null` if any required integer field is missing.
  static HomeWidgetThemeColors? tryFromJson(Map<String, Object?> json) {
    int? readInt(String key) {
      final value = json[key];
      return value is int ? value : null;
    }

    final surface = readInt('surface');
    final surfaceVariant = readInt('surfaceVariant');
    final border = readInt('border');
    final primary = readInt('primary');
    final onPrimary = readInt('onPrimary');
    final primaryContainer = readInt('primaryContainer');
    final onPrimaryContainer = readInt('onPrimaryContainer');
    final textPrimary = readInt('textPrimary');
    final textSecondary = readInt('textSecondary');
    if (surface == null ||
        surfaceVariant == null ||
        border == null ||
        primary == null ||
        onPrimary == null ||
        primaryContainer == null ||
        onPrimaryContainer == null ||
        textPrimary == null ||
        textSecondary == null) {
      return null;
    }
    return HomeWidgetThemeColors(
      surface: surface,
      surfaceVariant: surfaceVariant,
      border: border,
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: primaryContainer,
      onPrimaryContainer: onPrimaryContainer,
      textPrimary: textPrimary,
      textSecondary: textSecondary,
    );
  }
}

/// Versioned light/dark theme envelope persisted for native home screen widgets.
final class HomeWidgetTheme {
  /// Creates a theme envelope for [paletteId] with resolved [light] and [dark] tokens.
  const HomeWidgetTheme({
    this.schemaVersion = currentSchemaVersion,
    required this.paletteId,
    required this.light,
    required this.dark,
  });

  /// Builds a [HomeWidgetTheme] from the active [AppPalette].
  factory HomeWidgetTheme.fromPalette(AppPalette palette) {
    return HomeWidgetTheme(
      paletteId: palette.id,
      light: HomeWidgetThemeColors.fromColorScheme(palette.lightScheme),
      dark: HomeWidgetThemeColors.fromColorScheme(palette.darkScheme),
    );
  }

  /// Current supported schema version.
  static const int currentSchemaVersion = 1;

  /// Shared storage key read by native home screen widgets.
  static const String storageKey = 'msh_widget_theme';

  final int schemaVersion;
  final String paletteId;
  final HomeWidgetThemeColors light;
  final HomeWidgetThemeColors dark;

  /// Serializes this theme envelope to a JSON-compatible map.
  Map<String, Object?> toJson() => <String, Object?>{
    'schemaVersion': schemaVersion,
    'paletteId': paletteId,
    'light': light.toJson(),
    'dark': dark.toJson(),
  };

  /// Encodes this theme envelope as a JSON string.
  String toJsonString() => jsonEncode(toJson());

  /// Parses [raw] into a [HomeWidgetTheme], returning `null` if invalid or unsupported.
  static HomeWidgetTheme? tryFromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return null;
    }
    if (decoded is! Map<String, Object?>) return null;
    final schemaVersion = decoded['schemaVersion'];
    if (schemaVersion is! int || schemaVersion != currentSchemaVersion) {
      return null;
    }
    final paletteId = decoded['paletteId'];
    final rawLight = decoded['light'];
    final rawDark = decoded['dark'];
    if (paletteId is! String ||
        paletteId.trim().isEmpty ||
        rawLight is! Map<String, Object?> ||
        rawDark is! Map<String, Object?>) {
      return null;
    }
    final light = HomeWidgetThemeColors.tryFromJson(rawLight);
    final dark = HomeWidgetThemeColors.tryFromJson(rawDark);
    if (light == null || dark == null) return null;
    return HomeWidgetTheme(
      schemaVersion: schemaVersion,
      paletteId: paletteId,
      light: light,
      dark: dark,
    );
  }
}

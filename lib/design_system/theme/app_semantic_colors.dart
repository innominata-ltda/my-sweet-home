import 'package:flutter/material.dart';

/// Semantic status color tokens not provided by Material 3 [ColorScheme].
///
/// Both [light] and [dark] palettes maintain WCAG AA (>= 4.5:1) contrast
/// between every foreground/background pair.
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.onWarning,
    required this.warningContainer,
    required this.onWarningContainer,
  });

  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color warning;
  final Color onWarning;
  final Color warningContainer;
  final Color onWarningContainer;

  static const light = AppSemanticColors(
    success: Color(0xFF1B6B3A),
    onSuccess: Color(0xFFFFFFFF),
    successContainer: Color(0xFFD7F2DF),
    onSuccessContainer: Color(0xFF0F4423),
    warning: Color(0xFF8F4B00),
    onWarning: Color(0xFFFFFFFF),
    warningContainer: Color(0xFFFFEBCC),
    onWarningContainer: Color(0xFF4D2700),
  );

  static const dark = AppSemanticColors(
    success: Color(0xFF82D99D),
    onSuccess: Color(0xFF0A361B),
    successContainer: Color(0xFF174E2B),
    onSuccessContainer: Color(0xFFD0F2D8),
    warning: Color(0xFFF5B971),
    onWarning: Color(0xFF472500),
    warningContainer: Color(0xFF663700),
    onWarningContainer: Color(0xFFFFE6C2),
  );

  /// Returns the [AppSemanticColors] extension from [context], falling back
  /// to [light] or [dark] matching the ambient theme brightness.
  static AppSemanticColors of(BuildContext context) {
    final theme = Theme.of(context);
    final ext = theme.extension<AppSemanticColors>();
    if (ext != null) return ext;
    return theme.brightness == Brightness.dark ? dark : light;
  }

  @override
  AppSemanticColors copyWith({
    Color? success,
    Color? onSuccess,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? warning,
    Color? onWarning,
    Color? warningContainer,
    Color? onWarningContainer,
  }) {
    return AppSemanticColors(
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      warning: warning ?? this.warning,
      onWarning: onWarning ?? this.onWarning,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
    );
  }

  @override
  AppSemanticColors lerp(covariant AppSemanticColors? other, double t) {
    if (other == null) return this;
    return AppSemanticColors(
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      successContainer: Color.lerp(
        successContainer,
        other.successContainer,
        t,
      )!,
      onSuccessContainer: Color.lerp(
        onSuccessContainer,
        other.onSuccessContainer,
        t,
      )!,
      warning: Color.lerp(warning, other.warning, t)!,
      onWarning: Color.lerp(onWarning, other.onWarning, t)!,
      warningContainer: Color.lerp(
        warningContainer,
        other.warningContainer,
        t,
      )!,
      onWarningContainer: Color.lerp(
        onWarningContainer,
        other.onWarningContainer,
        t,
      )!,
    );
  }
}

/// Convenience getter for semantic status colors on [BuildContext].
extension AppSemanticColorsContext on BuildContext {
  AppSemanticColors get semanticColors => AppSemanticColors.of(this);
}

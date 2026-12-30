library;

/// Shared masking helpers for privacy mode (`hideValues`) across financial UI.
abstract final class AppMaskedMoney {
  static const String maskedValue = 'R\$ ••••';
  static const String hiddenSemanticValue = 'valor oculto';

  /// Returns [masked] when [hideValues] is true, otherwise [formatted].
  static String format(
    String formatted, {
    required bool hideValues,
    String masked = maskedValue,
  }) => hideValues ? masked : formatted;

  /// Returns a safe semantic label value when [hideValues] is true.
  static String semanticLabel(
    String formatted, {
    required bool hideValues,
    String hiddenLabel = hiddenSemanticValue,
  }) => hideValues ? hiddenLabel : formatted;
}

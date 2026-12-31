/// Representation of monetary amounts in integer cents.
///
/// All monetary operations in the application MUST use [Money]. The use of [double]
/// for money is forbidden outside of [Money.fromDouble] (RN-001, RN-002).
///
/// Implemented as an `extension type` over `int` for zero allocation cost
/// in large lists (implicit ADR in plan.md of SPEC-001).
library;

extension type const Money(int cents) implements Object {
  // ---------------------------------------------------------------------------
  // Arithmetic — closed under Money (RN-001)
  // ---------------------------------------------------------------------------

  Money operator +(Money other) => Money(cents + other.cents);
  Money operator -(Money other) => Money(cents - other.cents);
  bool operator <(Money other) => cents < other.cents;
  bool operator <=(Money other) => cents <= other.cents;
  bool operator >(Money other) => cents > other.cents;
  bool operator >=(Money other) => cents >= other.cents;

  /// Multiplication by an integer factor.
  Money times(int factor) => Money(cents * factor);

  /// Multiplies and rounds to the nearest cent.
  /// Usage: unit price × quantity in thousandths.
  Money timesRatio(int numerator, int denominator) {
    assert(denominator != 0, 'denominator must not be zero');
    return Money(((cents * numerator) / denominator).round());
  }

  /// Divides [this] into [parts] integer installments, distributing the remainder.
  ///
  /// Example: Money(100).split(3) → [34, 33, 33]  (sum = 100)
  /// Never loses cents: first installment(s) receive the remainder.
  List<Money> split(int parts) {
    assert(parts > 0, 'parts must be positive');
    final base = cents ~/ parts;
    final remainder = cents % parts;
    return List<Money>.generate(
      parts,
      (i) => i < remainder ? Money(base + 1) : Money(base),
    );
  }

  // ---------------------------------------------------------------------------
  // Constant values
  // ---------------------------------------------------------------------------

  static const Money zero = Money(0);

  // ---------------------------------------------------------------------------
  // Parsing pt-BR (RN-002, CA-1.3)
  // ---------------------------------------------------------------------------

  /// Attempts to parse a pt-BR formatted string to [Money].
  ///
  /// Accepted formats:
  ///   - `"12"` → Money(1200)
  ///   - `"12,3"` → Money(1230)
  ///   - `"12,30"` → Money(1230)
  ///   - `"1.234,56"` → Money(123456)
  ///   - `"R$ 1.234,56"` → Money(123456)
  ///   - `"-12,50"` → Money(-1250)
  ///
  /// Returns `null` if the format is not recognized.
  static Money? tryParsePtBr(String raw) {
    // Strip whitespace, currency symbol, and thousands separators
    var s = raw
        .trim()
        .replaceAll(RegExp(r'R\$\s*'), '')
        .replaceAll('.', '')
        .trim();

    // Negative sign
    final negative = s.startsWith('-');
    if (negative) s = s.substring(1);

    // Validate: allowed digits with at most one comma
    if (!RegExp(r'^\d+(?:,\d{1,2})?$').hasMatch(s)) return null;

    int cents;
    if (s.contains(',')) {
      final parts = s.split(',');
      final intPart = int.parse(parts[0]);
      final decStr = parts[1].padRight(2, '0'); // "3" → "30"
      final decPart = int.parse(decStr);
      cents = intPart * 100 + decPart;
    } else {
      cents = int.parse(s) * 100;
    }

    return Money(negative ? -cents : cents);
  }

  /// Parses either pt-BR (`"1.234,56"`, `"19,99"`) or dot-decimal (`"19.99"`,
  /// `"1,234.56"`) monetary strings into exact integer cents without using
  /// floating-point arithmetic.
  ///
  /// Returns `null` if the format is not recognized.
  static Money? tryParseFlexible(String raw) {
    var s = raw.trim().replaceAll(RegExp(r'R\$\s*'), '').trim();
    if (s.isEmpty) return null;

    final negative = s.startsWith('-');
    if (negative) s = s.substring(1).trim();
    if (s.isEmpty) return null;

    final lastComma = s.lastIndexOf(',');
    final lastDot = s.lastIndexOf('.');

    String intDigits;
    String decDigits = '';

    if (lastComma >= 0 && lastDot >= 0) {
      final decimalSep = lastComma > lastDot ? ',' : '.';
      final thousandsSep = decimalSep == ',' ? '.' : ',';
      final parts = s.split(decimalSep);
      if (parts.length != 2) return null;
      intDigits = parts[0].replaceAll(thousandsSep, '');
      decDigits = parts[1];
    } else if (lastComma >= 0) {
      final parts = s.split(',');
      if (parts.length == 2 && parts[1].length <= 2) {
        intDigits = parts[0];
        decDigits = parts[1];
      } else if (RegExp(r'^\d{1,3}(?:,\d{3})+$').hasMatch(s)) {
        intDigits = s.replaceAll(',', '');
      } else {
        return null;
      }
    } else if (lastDot >= 0) {
      final parts = s.split('.');
      if (parts.length == 2 && parts[1].length <= 2) {
        intDigits = parts[0];
        decDigits = parts[1];
      } else if (RegExp(r'^\d{1,3}(?:\.\d{3})+$').hasMatch(s)) {
        intDigits = s.replaceAll('.', '');
      } else {
        return null;
      }
    } else {
      intDigits = s;
    }

    if (!RegExp(r'^\d+$').hasMatch(intDigits)) return null;
    if (decDigits.isNotEmpty && !RegExp(r'^\d{1,2}$').hasMatch(decDigits)) {
      return null;
    }

    final intPart = int.tryParse(intDigits);
    if (intPart == null) return null;
    final decPart = decDigits.isEmpty
        ? 0
        : int.parse(decDigits.padRight(2, '0'));
    final cents = intPart * 100 + decPart;
    return Money(negative ? -cents : cents);
  }

  /// Converts from a [double] — **only for user input and OCR**.
  ///
  /// Prefer `tryParsePtBr` whenever possible. This constructor exists for the
  /// rare cases where input is supplied directly as double (e.g., OCR reader
  /// return value without raw string). Rounds to the nearest cent.
  // ignore: prefer_constructors_over_static_methods
  static Money fromDouble(double value) => Money((value * 100).round());

  // ---------------------------------------------------------------------------
  // Formatting (CA-1.1)
  // ---------------------------------------------------------------------------

  /// Formats as `R$ 1.234,56`.
  ///
  /// Negative values → `R$ -1.234,56`.
  String formatPtBr() => formatForLocale('pt_BR');

  /// Formats [this] using grouping and decimal separators matching [locale].
  ///
  /// For English locales (`en`, `en_US`), outputs `R$ 1,234.56` (or the custom
  /// [currencySymbol]). For Portuguese and other locales, outputs `R$ 1.234,56`.
  String formatForLocale(String locale, {String currencySymbol = r'R$'}) {
    final abs = cents.abs();
    final units = abs ~/ 100;
    final fraction = abs % 100;
    final isEn = locale.toLowerCase().startsWith('en');
    final thousandsSep = isEn ? ',' : '.';
    final decimalSep = isEn ? '.' : ',';

    final unitsStr = _formatThousands(units, separator: thousandsSep);
    final fractionStr = fraction.toString().padLeft(2, '0');

    final sign = cents < 0 ? '-' : '';
    return '$currencySymbol $sign$unitsStr$decimalSep$fractionStr';
  }

  static String _formatThousands(int n, {String separator = '.'}) {
    final s = n.toString();
    if (s.length <= 3) return s;
    final buf = StringBuffer();
    final offset = s.length % 3;
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (i - offset) % 3 == 0) buf.write(separator);
      buf.write(s[i]);
    }
    return buf.toString();
  }

  // Note: extension type cannot override Object.toString().
  // Call formatPtBr() explicitly or Money.toString will not be available.
}

import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/features/ocr/domain/column_detector.dart';

/// Primitive price, quantity, and unit parsers for receipt rows.

Money? extractPriceAtEnd(OcrRow row) {
  // 1. Tentar pegar o valor do segmento da direita
  final rightSeg = row.rightSegment;
  if (rightSeg != null) {
    final m = parsePriceCandidate(rightSeg.text);
    if (m != null && m.cents > 0) {
      return m;
    }
  }

  // 2. If no right segment, search value at end of line text
  final text = row.text.trim();
  final reg = RegExp(r'(?:R\$\s*)?(\d{1,5}[\.,]\d{2})\s*$');
  final match = reg.firstMatch(text);
  if (match != null) {
    return parseMoney(match.group(1)!);
  }

  return null;
}

Money? parsePriceCandidate(String raw) {
  final s = raw.trim();
  // Ignore lines with multiple numbers that are dates/keys or percentages at end
  if (s.endsWith('%')) return null;
  final lastPriceMatch = RegExp(r'(?:R\$\s*)?(\d{1,5}[\.,]\d{2})\s*$')
      .firstMatch(s);
  if (lastPriceMatch != null) {
    return parseMoney(lastPriceMatch.group(1)!);
  }
  if (s.toUpperCase().startsWith('R\$')) {
    return parseMoney(s);
  }
  return null;
}

Unit parseUnit(String? raw) {
  if (raw == null || raw.isEmpty) return Unit.un;
  final norm = raw.toLowerCase().trim();

  switch (norm) {
    case 'kg':
    case 'k6':
    case 'k9':
    case 'kilos':
    case 'kilo':
      return Unit.kg;
    case 'g':
    case 'gr':
    case 'gramas':
    case 'grama':
      return Unit.g;
    case 'l':
    case 'lt':
    case 'litro':
    case 'litros':
      return Unit.l;
    case 'ml':
    case 'mls':
      return Unit.ml;
    case 'pack':
    case 'pct':
    case 'pacote':
    case 'cx':
    case 'caixa':
    case 'fd':
    case 'fardo':
    case 'pk':
      return Unit.pack;
    case 'un':
    case 'uk':
    case '0n':
    case 'on':
    case 'ün':
    case '1n':
    case 'tur':
    case 'bt':
    case 'und':
    case 'unid':
    case 'unidade':
    case 'pc':
    case 'pç':
    case 'peça':
    case 'pt':
    case 'pote':
    case 'la':
    case 'lata':
    case 'tb':
    case 'tubo':
    case 'fr':
    case 'frasco':
    default:
      return Unit.un;
  }
}

Quantity parseQuantity(String rawVal, Unit unit) {
  final s = rawVal.trim().replaceAll(',', '.');
  final val = double.tryParse(s) ?? 1.0;

  final valueMilli = (val * 1000).round();
  return Quantity(valueMilli, unit);
}

Money? parseMoney(String raw) {
  var s = raw.trim();
  // If multiple space-separated tokens, extract only the last decimal value
  // to never concatenate two distinct numbers (e.g. "99 7.79" -> "7.79", "2.39 4.78" -> "4.78").
  final decimalMatches = RegExp(r'\d{1,6}[\.,]\d{1,2}').allMatches(s);
  if (decimalMatches.isNotEmpty) {
    s = decimalMatches.last.group(0)!;
  }
  final cleaned = s.replaceAll(RegExp(r'R\$\s*'), '').trim();
  if (RegExp(r'^\d+\.\d{1,2}$').hasMatch(cleaned)) {
    s = s.replaceAll('.', ',');
  }

  return Money.tryParsePtBr(s) ??
      Money.fromDouble(
        double.tryParse(
              s.replaceAll(RegExp(r'[^\d,\.]'), '').replaceAll(',', '.'),
            ) ??
            0.0,
      );
}

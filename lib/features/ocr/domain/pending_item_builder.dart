import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/features/ocr/domain/column_detector.dart';
import 'package:my_sweet_home/features/ocr/domain/models/receipt_item_draft.dart';

class QtyMatch {
  final Quantity quantity;
  final Money unitPrice;
  final Money? totalPrice;
  final String textBefore;
  final String textAfter;

  const QtyMatch({
    required this.quantity,
    required this.unitPrice,
    this.totalPrice,
    required this.textBefore,
    required this.textAfter,
  });
}

/// Extrai a lista de itens ([ReceiptItemDraft]) de um documento de OCR ([OcrDocument])
/// ou de uma lista de linhas visuais ([OcrRow]).
///
/// Trata:
/// - Simple or 2-line wrapped description (CA-2.2)
/// - Items weighed by kg/g with fractional quantity (e.g. 0.734 KG X 39.90 -> R$ 29.29) (CA-2.3)
/// - EAN/GTIN code and item number

class PendingItemBuilder {
  final List<OcrRow> _rows = [];
  final List<String> _textParts = [];
  String? _itemIndex;
  String? _ean;
  Quantity? _quantity;
  Money? _unitPrice;
  Money? _totalPrice;

  bool get hasData => _rows.isNotEmpty || _textParts.isNotEmpty;
  bool get hasIndex => _itemIndex != null;
  bool get hasPrice => _unitPrice != null || _totalPrice != null;

  void addQtyLine(OcrRow row, QtyMatch match) {
    _rows.add(row);
    _quantity = match.quantity;
    _unitPrice = match.unitPrice;
    if (match.totalPrice != null) {
      _totalPrice = match.totalPrice;
    }

    final textBefore = match.textBefore.trim();
    if (textBefore.isNotEmpty) {
      _extractIndexAndEanAndText(textBefore);
    }

    var textAfter = match.textAfter.trim();
    if (textAfter.isNotEmpty) {
      // Remove optional tax value in parentheses (e.g. "(11.04)") and repeated price at end
      textAfter = textAfter
          .replaceAll(RegExp(r'\(\s*\d+[\.,]\d{2}\s*\)'), ' ')
          .replaceAll(RegExp(r'(?:R\$\s*)?\d+[\.,]\d{2}\s*$'), ' ')
          .trim();
      if (textAfter.isNotEmpty) {
        _extractIndexAndEanAndText(textAfter);
      }
    }
  }

  void addDescriptionRowWithPrice(OcrRow row, Money price) {
    _rows.add(row);
    _totalPrice = price;

    final textWithoutPrice = _stripPriceFromText(row.text);
    if (textWithoutPrice.isNotEmpty) {
      _extractIndexAndEanAndText(textWithoutPrice);
    }
  }

  void addTextRow(OcrRow row) {
    _rows.add(row);
    final text = row.text.trim();
    if (text.isNotEmpty) {
      _extractIndexAndEanAndText(text);
    }
  }

  void _extractIndexAndEanAndText(String input) {
    var s = input.trim();

    if (_itemIndex == null) {
      final idxReg = RegExp(r'^#?(\d{1,3})[\.\)]?\s+');
      final match = idxReg.firstMatch(s);
      if (match != null) {
        _itemIndex = match.group(1);
        s = s.substring(match.end).trim();
      }
    }

    if (_ean == null) {
      // 1. Barcode/product code at start with possible leading characters corrupted by OCR
      // Ex: "T8912274", "Ta98632472837", "B410525146435", "V622210575975", "i 98005516373", "468435"
      final leadingCodeReg = RegExp(
        r'^(?:([A-Za-z0-9]{1,3})\s*)?([TiIlO0-9]{6,14})\b',
      );
      final leadingMatch = leadingCodeReg.firstMatch(s);
      if (leadingMatch != null) {
        final rawCode =
            '${leadingMatch.group(1) ?? ''}${leadingMatch.group(2)!}';
        final digitCount = rawCode.replaceAll(RegExp(r'[^0-9]'), '').length;
        if (digitCount >= 6) {
          _ean = rawCode
              .replaceAll(RegExp(r'[TtVv]'), '7')
              .replaceAll(RegExp(r'[BbAa]'), '8')
              .replaceAll(RegExp(r'[Ss]'), '5')
              .replaceAll(RegExp(r'[Gg]'), '6')
              .replaceAll(RegExp(r'[Oo]'), '0')
              .replaceAll(RegExp(r'[iIl]'), '1');
          s = s.substring(leadingMatch.end).trim();
        }
      }
    }

    if (_ean == null) {
      final eanReg = RegExp(r'\b(\d{6,14})\b');
      final match = eanReg.firstMatch(s);
      if (match != null) {
        _ean = match.group(1);
        s = s
            .replaceFirst(match.group(0)!, '')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
      }
    }

    // Limpa sufixos fiscais isolados (ST, FF, II, NN) caso tenham sobrado de textAfter
    if (RegExp(r'^(ST|FF|II|NN|T|F|I|N)$', caseSensitive: false).hasMatch(s)) {
      return;
    }

    if (s.isNotEmpty) {
      _textParts.add(s);
    }
  }

  String _stripPriceFromText(String text) {
    var s = text.trim();
    final reg = RegExp(r'(?:R\$\s*)?(\d{1,5}[\.,]\d{2})\s*$');
    final match = reg.firstMatch(s);
    if (match != null) {
      s = s.substring(0, match.start).trim();
    }
    return s;
  }

  ReceiptItemDraft? build() {
    final rawDesc = _textParts.join(' ').trim();
    if (rawDesc.isEmpty) return null;

    final qty = _quantity ?? const Quantity(1000, Unit.un);
    Money totalP = _totalPrice ?? Money.zero;
    Money unitP = _unitPrice ?? Money.zero;

    if (_unitPrice == null && _totalPrice != null) {
      if (qty.valueMilli > 0) {
        unitP = Money((_totalPrice!.cents * 1000 / qty.valueMilli).round());
      } else {
        unitP = _totalPrice!;
      }
    } else if (_unitPrice != null && _totalPrice == null) {
      final numerator = qty.valueMilli;
      const denominator = 1000;
      totalP = unitP.timesRatio(numerator, denominator);
    } else if (_unitPrice == null && _totalPrice == null) {
      return null;
    }

    double totalConf = 0.0;
    int countConf = 0;
    for (final r in _rows) {
      for (final e in r.elements) {
        totalConf += e.confidence;
        countConf++;
      }
      if (r.elements.isEmpty) {
        totalConf += r.averageConfidence;
        countConf++;
      }
    }
    final avgConf = countConf > 0 ? (totalConf / countConf) : 1.0;

    return ReceiptItemDraft(
      rawDescription: rawDesc,
      ean: _ean,
      quantity: qty,
      unitPrice: unitP,
      totalPrice: totalP,
      confidence: avgConf,
    );
  }
}

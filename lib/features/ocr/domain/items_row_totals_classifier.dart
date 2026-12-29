import 'package:my_sweet_home/features/ocr/domain/items_row_fiscal_classifier.dart';

/// Footer, totals, and payment row classifiers for receipt item parsing.

bool isEndOfItemsSection(String text) {
  final upper = text.toUpperCase();
  // Individual item discount does not terminate item list
  if (isItemDiscountOnly(upper)) return false;
  return isTotalsRow(upper) ||
      isPaymentRow(upper) ||
      isTaxOrIbptRow(upper) ||
      isComplementaryFiscalRow(upper);
}

bool isItemDiscountOnly(String upper) {
  final hasDiscountWord =
      upper.contains('DESCONTO') ||
      upper.contains('ABATIMENTO') ||
      upper.contains('ACRÉSCIMO') ||
      upper.contains('ACRESCIMO');
  if (!hasDiscountWord) return false;
  if (upper.contains('TOTAL') ||
      upper.contains('SUBTOTAL') ||
      upper.contains('PAGAR') ||
      upper.contains('BRUTO') ||
      upper.contains('LIQUIDO') ||
      upper.contains('LÍQUIDO')) {
    return false;
  }
  return true;
}

bool isFooterOrTotalsRow(String text) {
  final upper = text.toUpperCase();
  return isTotalsRow(upper) ||
      isPaymentRow(upper) ||
      isTaxOrIbptRow(upper) ||
      isComplementaryFiscalRow(upper);
}

bool isTotalsRow(String upper) {
  if (upper.startsWith('SUBTOTAL') ||
      upper.contains('SUB TOTAL') ||
      upper.contains('SUB-TOTAL') ||
      upper.contains('SOMA DOS ITENS') ||
      upper.contains('SOMA R\$')) {
    return true;
  }

  if (upper.contains('TOTAL DE ITENS') ||
      upper.contains('QTD. TOTAL') ||
      upper.contains('QTDE. TOTAL')) {
    return true;
  }

  if (upper.contains('TOTAL R\$') ||
      upper.contains('TOTAL GERAL') ||
      upper.contains('TOTAL A PAGAR') ||
      upper.contains('VALOR A PAGAR') ||
      upper.contains('A PAGAR R\$') ||
      upper.contains('A PAGAR') ||
      upper.contains('PASUR') ||
      upper.contains('PAGUR') ||
      upper.contains('VALOR TOTAL') ||
      upper.contains('TOTAL DOS ITENS') ||
      upper.contains('VALOR LÍQUIDO') ||
      upper.contains('VALOR LIQUIDO') ||
      upper.contains('TOTAL LÍQUIDO') ||
      upper.contains('TOTAL LIQUIDO') ||
      upper.contains('VALOR BRUTO') ||
      upper.contains('TOTAL BRUTO')) {
    return true;
  }

  if (upper.contains('DESCONTO') ||
      upper.contains('(-) DESCONTO') ||
      upper.contains('DESC. TOTAL') ||
      upper.contains('DESC TOTAL') ||
      upper.contains('ABATIMENTO') ||
      upper.contains('ACRÉSCIMO') ||
      upper.contains('ACRESCIMO')) {
    return true;
  }

  if (RegExp(r'^TOTAL\b').hasMatch(upper)) {
    return true;
  }

  return false;
}

bool isPaymentRow(String upper) {
  // 1. Payment method headers (including OCR noise like RHA PAGAMENTO / RMA PAGAMENTO)
  if (upper.contains('FORMA DE PAGAMENTO') ||
      upper.contains('FORMAS DE PAGAMENTO') ||
      upper.contains('FORMA PAGAMENTO') ||
      upper.contains('RMA PAGAMENTO') ||
      upper.contains('RHA PAGAMENTO') ||
      upper.contains('FORMA PAGTO') ||
      upper.contains('FORMAS PAGTO') ||
      upper.contains('FORMAS DE PAGTO') ||
      upper.contains('MEIO DE PAGAMENTO') ||
      upper.contains('MEIOS DE PAGAMENTO') ||
      upper.contains('CONDIÇÃO DE PAGAMENTO') ||
      upper.contains('CONDICAO DE PAGAMENTO') ||
      upper.startsWith('PAGAMENTO') ||
      upper.startsWith('PAGTO')) {
    return true;
  }

  // 2. Credit / Debit card and abbreviations or OCR noise (BTAO CREDITO, RTAO CREDITO)
  if (RegExp(r'\bCART[AÃ]O\s+(DE\s+)?(CR[EÉ]DITO|D[EÉ]BITO)\b')
          .hasMatch(upper) ||
      RegExp(r'\b(?:CA?RT[AÃ]O|BTA[O0]|RTA[O0])\s+(CR[EÉ]DITO|D[EÉ]BITO)\b')
          .hasMatch(upper) ||
      RegExp(r'\bC\.?\s*(CR[EÉ]DITO|D[EÉ]BITO)\b').hasMatch(upper) ||
      RegExp(r'\bCART[AÃ]O\s+DE\s+(COMPRAS|CONV[EÊ]NIO)\b').hasMatch(upper)) {
    return true;
  }

  // 3. Card brands, E-Commerce and EFT vouchers (COMPR:, IMPR:, UALUR:, SITEF)
  if (RegExp(
        r'\b(MASTERCARD|MASTER\s+CARD|VISA|ELO|HIPERCARD|AMEX|AMERICAN\s+EXPRESS|BANRICOMPRAS|BANRISUL|SITEF|REDE)\b',
      ).hasMatch(upper) ||
      RegExp(r'\bE[\s\-]?CO(?:MM|NN)ERCE\b').hasMatch(upper) ||
      RegExp(r'\b(?:COMPR|i?MPR)\s*:').hasMatch(upper) ||
      RegExp(r'\b(?:VALOR|UALUR|URLOR)\s*:').hasMatch(upper)) {
    return true;
  }

  // 4. Cash / Currency
  if (RegExp(r'\b(EM\s+)?DINHEIRO\b').hasMatch(upper) ||
      RegExp(r'\b(EM\s+)?ESP[EÉ]CIE\b').hasMatch(upper)) {
    return true;
  }

  // 5. PIX
  if (RegExp(r'\bPIX\b').hasMatch(upper)) {
    return true;
  }

  // 6. Food / meal vouchers
  if (upper.contains('VALE ALIMENTAÇÃO') ||
      upper.contains('VALE ALIMENTACAO') ||
      upper.contains('VALE REFEIÇÃO') ||
      upper.contains('VALE REFEICAO') ||
      upper.contains('VALE-ALIMENTAÇÃO') ||
      upper.contains('VALE-ALIMENTACAO') ||
      upper.contains('VALE-REFEIÇÃO') ||
      upper.contains('VALE-REFEICAO') ||
      RegExp(r'\b(TICKET|SODEXO|ALELO)\b').hasMatch(upper) ||
      RegExp(
        r'\bV\.[AR]\.|\bV\.?[AR]\.?\s+(ALIMENTA[CÇ][AÃ]O|REFEI[CÇ][AÃ]O)\b',
      ).hasMatch(upper)) {
    return true;
  }

  // 7. Troco
  if (RegExp(r'\bTROCO\b').hasMatch(upper)) {
    return true;
  }

  // 8. Valor pago / recebido (inclui Vl. Pago, Vlr Pago, URLOR PAGO, etc.)
  if (RegExp(r'\b(VALOR|URLOR|UALUR|VLR?\.?|TOTAL)\s+PAG[O0]\b')
          .hasMatch(upper) ||
      RegExp(r'\bVL\.?\s*PAG[O0]\b').hasMatch(upper) ||
      RegExp(r'\b(VALOR|VLR?\.?|TOTAL)\s+RECEBIDO\b').hasMatch(upper) ||
      RegExp(r'\bVL\.?\s*RECEBIDO\b').hasMatch(upper)) {
    return true;
  }

  return false;
}

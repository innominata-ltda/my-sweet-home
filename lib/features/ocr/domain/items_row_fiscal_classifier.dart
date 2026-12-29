/// Fiscal and tax row classifiers for receipt item parsing.

bool isTaxOrIbptRow(String upper) {
  // 1. IBPT tax mentions
  if (upper.contains('IBPT')) {
    return true;
  }

  // 2. Tributos e impostos
  if (RegExp(r'\bTRIBUTOS?\b').hasMatch(upper) ||
      upper.contains('TRIB TOTAIS') ||
      upper.contains('TOTAIS INCID')) {
    return true;
  }

  // 3. Variations of "Valor aproximado dos tributos" / "Val aprox" / "Vl. Aprox"
  if (RegExp(r'\b(VAL(OR)?|VLR?)\.?\s*APROX(IMADO)?\b').hasMatch(upper) ||
      upper.contains('APROX TRIBUTOS')) {
    return true;
  }

  // 4. Tax transparency law (Law 12.741/2012)
  if (RegExp(r'\b12\.?741(?:/2012)?\b').hasMatch(upper) ||
      upper.contains('TRANSPARÊNCIA FISCAL') ||
      upper.contains('TRANSPARENCIA FISCAL')) {
    return true;
  }

  // 5. Specific taxes and tax deductions
  if (upper.contains('IMPOSTOS INCIDENTES') ||
      upper.contains('IMPOSTO INCIDENTE') ||
      upper.contains('TOTAL DE IMPOSTOS') ||
      upper.contains('VALOR DOS IMPOSTOS') ||
      upper.contains('CARGA TRIBUTÁRIA') ||
      upper.contains('CARGA TRIBUTARIA') ||
      upper.contains('BASE DE CÁLCULO') ||
      upper.contains('BASE DE CALCULO') ||
      upper.contains('BASE CÁLC') ||
      upper.contains('BASE CALC') ||
      upper.contains('VALOR DO ICMS') ||
      upper.contains('VALOR ICMS') ||
      upper.contains('ICMS ST') ||
      upper.contains('ICMS NORMAL') ||
      upper.contains('ALÍQUOTA ICMS') ||
      upper.contains('ALIQUOTA ICMS') ||
      upper.contains('PIS/COFINS') ||
      upper.contains('PIS / COFINS') ||
      upper.contains('ISSQN')) {
    return true;
  }

  return false;
}

bool isComplementaryFiscalRow(String upper) {
  // 1. Chave de acesso e consulta pela chave
  if (upper.contains('CHAVE DE ACESSO') ||
      upper.contains('CHAVE ACESSO') ||
      upper.contains('CONSULTA PELA CHAVE') ||
      upper.contains('CONSULTE PELA CHAVE') ||
      upper.contains('CONSULTA DA CHAVE') ||
      upper.contains('PELA CHAVE DE ACESSO') ||
      upper.contains('SEFAZ') ||
      upper.contains('HTTP://') ||
      upper.contains('HTTPS://') ||
      (upper.contains('CHAVE:') && RegExp(r'\b\d{4}\b').hasMatch(upper))) {
    return true;
  }

  // 44-digit access key (often grouped in blocks of 4)
  if (RegExp(r'(?:\d{4}[\s\.-]?){11}').hasMatch(upper)) {
    return true;
  }

  // 2. Authorization protocol (including OCR typos like PROTOCALO / AUTORLZACAO)
  if (upper.contains('PROTOCOLO DE AUTORIZAÇÃO') ||
      upper.contains('PROTOCOLO DE AUTORIZACAO') ||
      upper.contains('PROTOCALO DE AUTORIZACAO') ||
      upper.contains('PROTOCOLO AUTORIZAÇÃO') ||
      upper.contains('PROTOCOLO AUTORIZACAO') ||
      upper.contains('PROTOCOLO:') ||
      upper.contains('PROT. AUTORIZAÇÃO') ||
      upper.contains('PROT. AUTORIZACAO') ||
      upper.contains('DATA DE AUTORIZACAO') ||
      upper.contains('DATA DE AUTORIZAÇÃO') ||
      upper.contains('DATA DE AUTORLZACAO') ||
      upper.contains('NÚMERO DE AUTORIZAÇÃO') ||
      upper.contains('NUMERO DE AUTORIZACAO') ||
      upper.contains('AUTORIZAÇÃO DE USO') ||
      upper.contains('AUTORIZACAO DE USO')) {
    return true;
  }

  // 3. Consumer (unidentified / CPF / CNPJ)
  if (upper.contains('CONSUMIDOR NÃO IDENTIFICADO') ||
      upper.contains('CONSUMIDOR NAO IDENTIFICADO') ||
      (upper.contains('NÃO IDENTIFICADO') && upper.contains('CONSUMIDOR')) ||
      (upper.contains('NAO IDENTIFICADO') && upper.contains('CONSUMIDOR')) ||
      upper.contains('CPF DO CONSUMIDOR') ||
      upper.contains('CNPJ DO CONSUMIDOR') ||
      upper.contains('CPF/CNPJ DO CONSUMIDOR') ||
      upper.contains('CONSUMIDOR - CPF') ||
      upper.contains('CONSUMIDOR CPF') ||
      upper.contains('CONSUMIDOR CNPJ') ||
      upper.contains('IDENTIFICAÇÃO DO CONSUMIDOR') ||
      upper.contains('IDENTIFICACAO DO CONSUMIDOR') ||
      upper.contains('DADOS DO CONSUMIDOR') ||
      upper.contains('DESTINATÁRIO') ||
      upper.contains('DESTINATARIO')) {
    return true;
  }

  // 4. QR Code e consulta via leitor
  if (upper.contains('QR CODE') ||
      upper.contains('QRCODE') ||
      upper.contains('LEITOR DE QR') ||
      upper.contains('CONSULTA VIA LEITOR') ||
      upper.contains('CONSULTE PELO QR') ||
      upper.contains('CONSULTA POR QR')) {
    return true;
  }

  // 5. Documentos, Procon, TEF e metadados fiscais adicionais
  if (upper.contains('VIA CONSUMIDOR') ||
      upper.contains('VIA DO CONSUMIDOR') ||
      upper.contains('VIA CLIENTE') ||
      upper.contains('VIA ESTABELECIMENTO') ||
      upper.contains('DOCUMENTO AUXILIAR') ||
      upper.contains('DOCUNENTO AUXILIAR') ||
      upper.contains('AMBIENTE DE HOMOLOGAÇÃO') ||
      upper.contains('AMBIENTE DE HOMOLOGACAO') ||
      upper.contains('EMITIDA EM HOMOLOGAÇÃO') ||
      upper.contains('EMITIDA EM HOMOLOGACAO') ||
      upper.contains('EMITIDA EM CONTINGENCIA') ||
      upper.contains('EMITIDA EM CONTINGÊNCIA') ||
      upper.contains('EMITIDA EN CONTINGENCIA') ||
      upper.contains('PENDENTE DE AUTORIZACAO') ||
      upper.contains('PENDENTE DE AUTORIZAÇÃO') ||
      upper.contains('EXTRATO SAT') ||
      upper.contains('CUPOM FISCAL ELETRÔNICO') ||
      upper.contains('CUPOM FISCAL ELETRONICO') ||
      upper.contains('CHECKOUT:') ||
      upper.contains('ECKOUT:') ||
      upper.contains('PROCON') ||
      upper.contains('NOTA LEGAL') ||
      upper.contains('RECEITA CIDADA') ||
      upper.contains('TORPEDO PREMIADO') ||
      upper.contains('DEIXOU DE ECONOMIZAR') ||
      upper.contains('TRANSACAO APROVADA') ||
      upper.contains('TRANSAÇÃO APROVADA')) {
    return true;
  }

  return false;
}

import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/text/normalizer.dart';

void main() {
  group('foldAccents', () {
    test('lowercases and folds common Latin diacritics', () {
      expect(foldAccents('P\u00e3o de A\u00e7\u00facar'), 'pao de acucar');
      expect(foldAccents('CAF\u00c9 COM LEITE'), 'cafe com leite');
      expect(foldAccents('\u00c1gua'), 'agua');
      expect(foldAccents('Feij\u00e3o'), 'feijao');
      expect(foldAccents(''), '');
    });
  });
}

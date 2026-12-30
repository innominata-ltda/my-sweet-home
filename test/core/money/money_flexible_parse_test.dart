import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/money/money.dart';

void main() {
  group('Money.tryParseFlexible', () {
    test('parses pt-BR and dot-decimal values into exact integer cents', () {
      expect(Money.tryParseFlexible('19,99')?.cents, 1999);
      expect(Money.tryParseFlexible('19.99')?.cents, 1999);
      expect(Money.tryParseFlexible('1.234,56')?.cents, 123456);
      expect(Money.tryParseFlexible('1,234.56')?.cents, 123456);
      expect(Money.tryParseFlexible('R\$ 1.234,56')?.cents, 123456);
      expect(Money.tryParseFlexible('12,5')?.cents, 1250);
      expect(Money.tryParseFlexible('12')?.cents, 1200);
      expect(Money.tryParseFlexible('-19.99')?.cents, -1999);
      expect(Money.tryParseFlexible('1.234')?.cents, 123400);
    });

    test('returns null on invalid inputs', () {
      expect(Money.tryParseFlexible(''), isNull);
      expect(Money.tryParseFlexible('abc'), isNull);
      expect(Money.tryParseFlexible('12,345')?.cents, 1234500);
      expect(Money.tryParseFlexible('12,34,56'), isNull);
    });
  });
}

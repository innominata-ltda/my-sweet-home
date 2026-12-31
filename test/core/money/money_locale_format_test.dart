import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/money/money.dart';

void main() {
  group('Money.formatForLocale', () {
    test('formats Portuguese locales with dot thousands and comma decimal', () {
      expect(const Money(123456).formatForLocale('pt'), r'R$ 1.234,56');
      expect(const Money(123456).formatForLocale('pt_BR'), r'R$ 1.234,56');
      expect(const Money(-123456).formatForLocale('pt_BR'), r'R$ -1.234,56');
      expect(const Money(0).formatForLocale('pt_BR'), r'R$ 0,00');
      expect(const Money(5).formatForLocale('pt_BR'), r'R$ 0,05');
    });

    test('formats English locales with comma thousands and dot decimal', () {
      expect(const Money(123456).formatForLocale('en'), r'R$ 1,234.56');
      expect(const Money(123456).formatForLocale('en_US'), r'R$ 1,234.56');
      expect(const Money(-123456).formatForLocale('en_US'), r'R$ -1,234.56');
      expect(const Money(0).formatForLocale('en_US'), r'R$ 0.00');
      expect(
        const Money(123456).formatForLocale('en_US', currencySymbol: r'$'),
        r'$ 1,234.56',
      );
    });

    test('formatPtBr delegates identically to formatForLocale pt_BR', () {
      for (final cents in [0, 5, 100, 123456, -9876543]) {
        final money = Money(cents);
        expect(money.formatPtBr(), money.formatForLocale('pt_BR'));
      }
    });
  });
}

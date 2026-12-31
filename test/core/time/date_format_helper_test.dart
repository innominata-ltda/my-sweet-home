import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/time/date_format_helper.dart';

void main() {
  group('date_format_helper', () {
    final sample = DateTime(2026, 3, 5, 9, 4);

    test('formatShortDate orders day and month by locale', () {
      expect(formatShortDate(sample, 'pt'), '05/03/2026');
      expect(formatShortDate(sample, 'pt_BR'), '05/03/2026');
      expect(formatShortDate(sample, 'en'), '03/05/2026');
      expect(formatShortDate(sample, 'en_US'), '03/05/2026');
    });

    test('formatDateTime appends HH:mm with locale-aware date', () {
      expect(formatDateTime(sample, 'pt_BR'), '05/03/2026 09:04');
      expect(formatDateTime(sample, 'en_US'), '03/05/2026 09:04');
    });
  });
}

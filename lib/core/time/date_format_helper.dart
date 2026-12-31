/// Pure-core locale-aware date and time formatting helpers.
///
/// Keeps `lib/core/` free of external `intl` dependencies while matching
/// day/month order for English (`MM/dd/yyyy`) and Portuguese (`dd/MM/yyyy`).
String formatShortDate(DateTime date, String locale) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  final year = date.year.toString().padLeft(4, '0');
  if (locale.toLowerCase().startsWith('en')) {
    return '$month/$day/$year';
  }
  return '$day/$month/$year';
}

/// Formats [date] with locale-aware short date order followed by `HH:mm`.
String formatDateTime(DateTime date, String locale) {
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return '${formatShortDate(date, locale)} $hour:$minute';
}

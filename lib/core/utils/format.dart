import 'package:intl/intl.dart';

/// Locale-aware display formatting.
abstract final class Format {
  /// `5 Dec 2026` (local time).
  static String date(DateTime t, String locale) => DateFormat.yMMMd(locale).format(t.toLocal());

  /// `5 Dec, 14:30` (local time).
  static String dateTime(DateTime t, String locale) => DateFormat('d MMM, HH:mm', locale).format(t.toLocal());

  /// `14:30` (local time).
  static String clock(DateTime t, String locale) => DateFormat('HH:mm', locale).format(t.toLocal());

  /// `2 h 15 min`, `45 min`.
  static String duration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    if (h == 0) {
      return '$m min';
    }
    return m == 0 ? '$h h' : '$h h $m min';
  }

  /// `850 m`, `2.3 km`, `14 km`.
  static String distance(double meters) {
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    final km = meters / 1000;
    return km < 10 ? '${km.toStringAsFixed(1)} km' : '${km.round()} km';
  }
}

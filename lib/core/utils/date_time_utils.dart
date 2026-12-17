/// Local calendar date (`YYYY-MM-DD`), local time (`HH:mm`), and
/// nearest-minute duration helpers aligned with FitPulse Firestore contracts.
abstract final class FitPulseDateTime {
  static final RegExp _datePattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
  static final RegExp _timePattern = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$');

  /// Formats [date] as a local calendar date string (`YYYY-MM-DD`).
  static String formatLocalDate(DateTime date) {
    final local = date.isUtc ? date.toLocal() : date;
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Parses a strict `YYYY-MM-DD` calendar date, returning `null` for invalid
  /// formats or impossible calendar dates such as `2026-02-30`.
  static DateTime? tryParseLocalDate(String? raw) {
    if (raw == null) return null;
    final match = _datePattern.firstMatch(raw.trim());
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final parsed = DateTime(year, month, day);
    if (parsed.year != year || parsed.month != month || parsed.day != day) {
      return null;
    }
    return parsed;
  }

  /// Formats [dateTime] as local 24-hour `HH:mm`.
  static String formatLocalTime(DateTime dateTime) {
    final local = dateTime.isUtc ? dateTime.toLocal() : dateTime;
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  /// Returns `true` if [raw] is a valid 24-hour `HH:mm` string.
  static bool isValidLocalTime(String? raw) {
    if (raw == null) return false;
    return _timePattern.hasMatch(raw.trim());
  }

  /// Computes nearest-minute rounded duration between [start] and [end],
  /// matching the Firestore Rules sleep rounding convention (`>= 30s` rounds up).
  static int nearestMinuteDifference(DateTime start, DateTime end) {
    final diffMs = end.millisecondsSinceEpoch - start.millisecondsSinceEpoch;
    if (diffMs <= 0) {
      throw ArgumentError('End time must be after start time.');
    }
    return (diffMs + 30000) ~/ 60000;
  }
}

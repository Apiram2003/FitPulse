import 'dart:convert';

import '../../settings/models/app_settings.dart';

/// Device-local reminder schedule settings stored per UID in SharedPreferences.
///
/// Account-synchronised toggles, quiet hours, and privacy live in Firestore
/// `users/{uid}/settings/preferences` via [AppSettings]. Reminder-specific
/// times and intervals are stored locally per UID because the approved
/// Firestore schema does not include per-reminder time fields.
class NotificationScheduleConfig {
  const NotificationScheduleConfig({
    this.workoutLeadMinutes = 30,
    this.workoutFallbackTime = '18:00',
    this.breakfastTime = '08:00',
    this.lunchTime = '12:30',
    this.dinnerTime = '19:00',
    this.snackEnabled = false,
    this.snackTime = '16:00',
    this.waterIntervalHours = 2,
    this.waterStartTime = '08:00',
    this.waterEndTime = '20:00',
    this.sleepBedtime = '22:30',
    this.goalReminderTime = '18:00',
    this.dailySummaryTime = '20:30',
  });

  static const List<int> allowedWorkoutLeadMinutes = [0, 15, 30, 60];
  static const List<int> allowedWaterIntervals = [1, 2, 3, 4];

  final int workoutLeadMinutes;
  final String workoutFallbackTime;
  final String breakfastTime;
  final String lunchTime;
  final String dinnerTime;
  final bool snackEnabled;
  final String snackTime;
  final int waterIntervalHours;
  final String waterStartTime;
  final String waterEndTime;
  final String sleepBedtime;
  final String goalReminderTime;
  final String dailySummaryTime;

  factory NotificationScheduleConfig.fromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) {
      return const NotificationScheduleConfig();
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return NotificationScheduleConfig.fromMap(map);
    } catch (_) {
      return const NotificationScheduleConfig();
    }
  }

  factory NotificationScheduleConfig.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const NotificationScheduleConfig();
    final lead = (map['workoutLeadMinutes'] as num?)?.toInt() ?? 30;
    final waterInt = (map['waterIntervalHours'] as num?)?.toInt() ?? 2;
    return NotificationScheduleConfig(
      workoutLeadMinutes: allowedWorkoutLeadMinutes.contains(lead) ? lead : 30,
      workoutFallbackTime: _validTimeOr(
        map['workoutFallbackTime'] as String?,
        '18:00',
      ),
      breakfastTime: _validTimeOr(map['breakfastTime'] as String?, '08:00'),
      lunchTime: _validTimeOr(map['lunchTime'] as String?, '12:30'),
      dinnerTime: _validTimeOr(map['dinnerTime'] as String?, '19:00'),
      snackEnabled: map['snackEnabled'] == true,
      snackTime: _validTimeOr(map['snackTime'] as String?, '16:00'),
      waterIntervalHours: allowedWaterIntervals.contains(waterInt)
          ? waterInt
          : 2,
      waterStartTime: _validTimeOr(map['waterStartTime'] as String?, '08:00'),
      waterEndTime: _validTimeOr(map['waterEndTime'] as String?, '20:00'),
      sleepBedtime: _validTimeOr(map['sleepBedtime'] as String?, '22:30'),
      goalReminderTime: _validTimeOr(
        map['goalReminderTime'] as String?,
        '18:00',
      ),
      dailySummaryTime: _validTimeOr(
        map['dailySummaryTime'] as String?,
        '20:30',
      ),
    );
  }

  static String _validTimeOr(String? value, String fallback) {
    if (value != null && ReminderTimeUtils.isValidTime(value)) {
      return value;
    }
    return fallback;
  }

  Map<String, dynamic> toMap() => {
    'workoutLeadMinutes': workoutLeadMinutes,
    'workoutFallbackTime': workoutFallbackTime,
    'breakfastTime': breakfastTime,
    'lunchTime': lunchTime,
    'dinnerTime': dinnerTime,
    'snackEnabled': snackEnabled,
    'snackTime': snackTime,
    'waterIntervalHours': waterIntervalHours,
    'waterStartTime': waterStartTime,
    'waterEndTime': waterEndTime,
    'sleepBedtime': sleepBedtime,
    'goalReminderTime': goalReminderTime,
    'dailySummaryTime': dailySummaryTime,
  };

  String toJsonString() => jsonEncode(toMap());

  NotificationScheduleConfig copyWith({
    int? workoutLeadMinutes,
    String? workoutFallbackTime,
    String? breakfastTime,
    String? lunchTime,
    String? dinnerTime,
    bool? snackEnabled,
    String? snackTime,
    int? waterIntervalHours,
    String? waterStartTime,
    String? waterEndTime,
    String? sleepBedtime,
    String? goalReminderTime,
    String? dailySummaryTime,
  }) {
    return NotificationScheduleConfig(
      workoutLeadMinutes: workoutLeadMinutes ?? this.workoutLeadMinutes,
      workoutFallbackTime: workoutFallbackTime ?? this.workoutFallbackTime,
      breakfastTime: breakfastTime ?? this.breakfastTime,
      lunchTime: lunchTime ?? this.lunchTime,
      dinnerTime: dinnerTime ?? this.dinnerTime,
      snackEnabled: snackEnabled ?? this.snackEnabled,
      snackTime: snackTime ?? this.snackTime,
      waterIntervalHours: waterIntervalHours ?? this.waterIntervalHours,
      waterStartTime: waterStartTime ?? this.waterStartTime,
      waterEndTime: waterEndTime ?? this.waterEndTime,
      sleepBedtime: sleepBedtime ?? this.sleepBedtime,
      goalReminderTime: goalReminderTime ?? this.goalReminderTime,
      dailySummaryTime: dailySummaryTime ?? this.dailySummaryTime,
    );
  }
}

/// Pure helpers for reminder time validation, quiet-hours evaluation, and
/// deterministic 31-bit notification IDs.
abstract final class ReminderTimeUtils {
  static final RegExp _hhmmRegex = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$');

  static bool isValidTime(String value) => _hhmmRegex.hasMatch(value);

  /// Returns minutes since midnight `[0, 1439]`, or `null` if invalid.
  static int? toMinutes(String hhmm) {
    final match = _hhmmRegex.firstMatch(hhmm);
    if (match == null) return null;
    final h = int.parse(match.group(1)!);
    final m = int.parse(match.group(2)!);
    return h * 60 + m;
  }

  /// Formats minutes since midnight `[0, 1439]` to `HH:mm`.
  static String fromMinutes(int totalMinutes) {
    final normalized = ((totalMinutes % 1440) + 1440) % 1440;
    final h = (normalized ~/ 60).toString().padLeft(2, '0');
    final m = (normalized % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// Evaluates whether [minuteOfDay] (`0..1439`) falls inside [quietHours].
  ///
  /// Supports overnight intervals (e.g. `22:00` to `07:00`) as well as
  /// same-day intervals (e.g. `13:00` to `15:00`). Start is inclusive, end is
  /// exclusive. If start equals end, quiet hours match nothing.
  static bool isMinuteInQuietHours(
    int minuteOfDay,
    QuietHoursModel quietHours,
  ) {
    if (!quietHours.enabled) return false;
    final start = toMinutes(quietHours.startTime);
    final end = toMinutes(quietHours.endTime);
    if (start == null || end == null || start == end) return false;
    if (start < end) {
      return minuteOfDay >= start && minuteOfDay < end;
    }
    // Overnight interval: e.g. 22:00..07:00 -> >= 1320 OR < 420.
    return minuteOfDay >= start || minuteOfDay < end;
  }

  static bool isTimeInQuietHours(String hhmm, QuietHoursModel quietHours) {
    final mins = toMinutes(hhmm);
    if (mins == null) return false;
    return isMinuteInQuietHours(mins, quietHours);
  }

  /// Computes daily water reminder slots (in minutes since midnight) between
  /// `waterStartTime` and `waterEndTime` at `waterIntervalHours` steps,
  /// capped at 12 slots/day and skipping any slot inside enabled quiet hours.
  static List<int> computeWaterReminderMinutes({
    required NotificationScheduleConfig config,
    required QuietHoursModel quietHours,
  }) {
    final start = toMinutes(config.waterStartTime);
    final end = toMinutes(config.waterEndTime);
    if (start == null || end == null || start >= end) return const [];
    final step = config.waterIntervalHours * 60;
    if (step <= 0) return const [];
    final slots = <int>[];
    for (var m = start; m <= end && slots.length < 12; m += step) {
      if (!isMinuteInQuietHours(m, quietHours)) {
        slots.add(m);
      }
    }
    return slots;
  }

  /// Generates a deterministic positive 31-bit integer notification ID using
  /// FNV-1a 32-bit hashing over `uid|category|slotKey`.
  static int stableId({
    required String uid,
    required String category,
    required String slotKey,
  }) {
    const int fnvPrime = 0x01000193;
    int hash = 0x811c9dc5;
    final input = '$uid|$category|$slotKey';
    for (final codeUnit in input.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * fnvPrime) & 0xFFFFFFFF;
    }
    final positive = hash & 0x7FFFFFFF;
    return positive == 0 ? 1 : positive;
  }

  /// Maps preferred workout weekday abbreviations (`mon`..`sun`) to Dart
  /// `DateTime.weekday` (`1` = Monday .. `7` = Sunday).
  static int? weekdayFromCode(String code) {
    switch (code) {
      case 'mon':
        return DateTime.monday;
      case 'tue':
        return DateTime.tuesday;
      case 'wed':
        return DateTime.wednesday;
      case 'thu':
        return DateTime.thursday;
      case 'fri':
        return DateTime.friday;
      case 'sat':
        return DateTime.saturday;
      case 'sun':
        return DateTime.sunday;
      default:
        return null;
    }
  }
}

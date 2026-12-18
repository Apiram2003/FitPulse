import 'dart:math' as math;

import '../../../core/utils/date_time_utils.dart';
import 'water_record.dart';

/// Daily hydration summary for a single local calendar date (`YYYY-MM-DD`).
class DailyWaterSummary {
  const DailyWaterSummary({
    required this.dateKey,
    required this.totalMl,
    required this.recordCount,
    required this.targetMl,
  });

  final String dateKey;
  final int totalMl;
  final int recordCount;
  final int? targetMl;

  bool get hasRecordedIntake => recordCount > 0;

  int? get remainingMl =>
      targetMl == null ? null : math.max(0, targetMl! - totalMl);

  double? get completionPercent =>
      (targetMl == null || targetMl! <= 0)
          ? null
          : (totalMl / targetMl!) * 100.0;

  double? get cappedProgress =>
      (targetMl == null || targetMl! <= 0)
          ? null
          : (totalMl / targetMl!).clamp(0.0, 1.0);

  bool get goalReached =>
      targetMl != null && targetMl! > 0 && totalMl >= targetMl!;
}

/// Multi-day hydration summary distinguishing unrecorded days from recorded days.
class WaterPeriodSummary {
  const WaterPeriodSummary({
    required this.days,
    required this.dailySummaries,
    required this.totalMl,
    required this.recordedDaysCount,
    required this.averageRecordedDailyMl,
  });

  final int days;
  final List<DailyWaterSummary> dailySummaries;
  final int totalMl;
  final int recordedDaysCount;

  /// Average intake across days that have at least one recorded entry (`null`
  /// when no days in the window have recorded intake).
  final double? averageRecordedDailyMl;
}

/// Reusable hydration calculation engine for M07.5, M07.7, and M07.8.
///
/// Water targets are user-configured wellness preferences, not medical advice.
class HydrationCalculator {
  const HydrationCalculator._();

  static const String disclaimer =
      'Water targets are personal wellness preferences, not medical hydration advice.';

  static const List<int> quickAddPresetsMl = [150, 250, 500, 750];

  static DailyWaterSummary summarizeDay(
    String dateKey,
    Iterable<WaterRecord> records, {
    int? targetMl,
  }) {
    var total = 0;
    var count = 0;
    for (final r in records) {
      if (r.recordDate == dateKey) {
        total += r.quantityMl;
        count++;
      }
    }
    return DailyWaterSummary(
      dateKey: dateKey,
      totalMl: total,
      recordCount: count,
      targetMl: (targetMl != null && targetMl > 0) ? targetMl : null,
    );
  }

  static WaterPeriodSummary summarizePeriod(
    Iterable<WaterRecord> records, {
    required DateTime endDate,
    required int days,
    int? targetMl,
  }) {
    final normalizedEnd = DateTime(endDate.year, endDate.month, endDate.day);
    final list = <DailyWaterSummary>[];
    var total = 0;
    var recordedDays = 0;

    for (var i = days - 1; i >= 0; i--) {
      final d = normalizedEnd.subtract(Duration(days: i));
      final key = FitPulseDateTime.formatLocalDate(d);
      final day = summarizeDay(key, records, targetMl: targetMl);
      list.add(day);
      total += day.totalMl;
      if (day.hasRecordedIntake) recordedDays++;
    }

    return WaterPeriodSummary(
      days: days,
      dailySummaries: List.unmodifiable(list),
      totalMl: total,
      recordedDaysCount: recordedDays,
      averageRecordedDailyMl: recordedDays > 0 ? total / recordedDays : null,
    );
  }
}

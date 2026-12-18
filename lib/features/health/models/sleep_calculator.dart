import '../../../core/utils/date_time_utils.dart';
import 'sleep_record.dart';

/// Sleep history filter periods.
enum SleepHistoryPeriod { today, last7Days, last30Days, all }

/// Daily sleep summary for a single calendar date.
class SleepDailySummary {
  const SleepDailySummary({
    required this.date,
    required this.totalMinutes,
    required this.sessionCount,
    required this.records,
    this.targetMinutes,
  });

  final String date;
  final int totalMinutes;
  final int sessionCount;
  final List<SleepRecord> records;
  final int? targetMinutes;

  int? get remainingMinutes {
    if (targetMinutes == null) return null;
    final diff = targetMinutes! - totalMinutes;
    return diff > 0 ? diff : 0;
  }

  double? get completionPercentage {
    if (targetMinutes == null || targetMinutes! <= 0) return null;
    return (totalMinutes / targetMinutes!) * 100.0;
  }

  double? get clampedProgress {
    final pct = completionPercentage;
    if (pct == null) return null;
    return (pct / 100.0).clamp(0.0, 1.0);
  }

  bool get goalReached =>
      targetMinutes != null && totalMinutes >= targetMinutes!;
}

/// Aggregated analytics summary across a list of sleep records.
class SleepAnalyticsSummary {
  const SleepAnalyticsSummary({
    required this.recordCount,
    required this.recordedDayCount,
    required this.totalMinutes,
    required this.averageDailyMinutes,
    required this.longestMinutes,
    required this.shortestMinutes,
    required this.averageQuality,
    required this.dailyTotals,
  });

  final int recordCount;
  final int recordedDayCount;
  final int totalMinutes;
  final double? averageDailyMinutes;
  final int? longestMinutes;
  final int? shortestMinutes;
  final double? averageQuality;
  final Map<String, int> dailyTotals;
}

/// Reusable calculation engine for M07.6 Sleep Tracking.
abstract final class SleepCalculator {
  static const int minSleepMinutes = 1;
  static const int maxSleepMinutes = 1440;
  static const int minGoalMinutes = 60;
  static const int maxGoalMinutes = 1440;
  static const int minQuality = 1;
  static const int maxQuality = 5;

  static const Map<int, String> qualityLabels = {
    1: 'Very poor',
    2: 'Poor',
    3: 'Fair',
    4: 'Good',
    5: 'Excellent',
  };

  /// Returns a human-readable label for a 1..5 user-reported sleep quality.
  static String qualityLabel(int? quality) =>
      quality == null ? 'Not rated' : (qualityLabels[quality] ?? 'Unknown');

  /// Assigns a sleep session to the local calendar date of wake-up.
  static String attributeSleepDate(DateTime wakeUpTime) =>
      FitPulseDateTime.formatLocalDate(wakeUpTime.toLocal());

  /// Calculates nearest-minute rounded time in bed matching `firestore.rules`.
  static int calculateTimeInBedMinutes(DateTime bedtime, DateTime wakeUpTime) {
    final inBedMs =
        wakeUpTime.toUtc().millisecondsSinceEpoch -
        bedtime.toUtc().millisecondsSinceEpoch;
    return (inBedMs + 30000) ~/ 60000;
  }

  /// Validates bedtime, wake-up time, awake duration, and technical bounds.
  static String? validateSleepInterval({
    required DateTime bedtime,
    required DateTime wakeUpTime,
    int awakeDurationMinutes = 0,
    DateTime? now,
  }) {
    final inBedMs =
        wakeUpTime.toUtc().millisecondsSinceEpoch -
        bedtime.toUtc().millisecondsSinceEpoch;
    if (inBedMs <= 0) {
      return 'Wake-up time must be after bedtime.';
    }
    final referenceNow = now ?? DateTime.now();
    if (wakeUpTime.isAfter(referenceNow)) {
      return 'Wake-up time cannot be in the future.';
    }
    if (awakeDurationMinutes < 0) {
      return 'Awake duration cannot be negative.';
    }
    if (awakeDurationMinutes * 60000 > inBedMs) {
      return 'Awake duration cannot exceed time in bed.';
    }
    final roundedInBed = (inBedMs + 30000) ~/ 60000;
    final sleepMinutes = roundedInBed - awakeDurationMinutes;
    if (sleepMinutes < minSleepMinutes) {
      return 'Sleep duration must be at least 1 minute.';
    }
    if (sleepMinutes > maxSleepMinutes) {
      return 'Single sleep record cannot exceed 24 hours ($maxSleepMinutes min).';
    }
    return null;
  }

  /// Calculates net sleep duration in minutes matching `firestore.rules`.
  static int calculateSleepDurationMinutes({
    required DateTime bedtime,
    required DateTime wakeUpTime,
    int awakeDurationMinutes = 0,
  }) {
    final inBedMs =
        wakeUpTime.toUtc().millisecondsSinceEpoch -
        bedtime.toUtc().millisecondsSinceEpoch;
    if (inBedMs <= 0) {
      throw ArgumentError('Wake-up time must be after bedtime.');
    }
    if (awakeDurationMinutes < 0 || awakeDurationMinutes * 60000 > inBedMs) {
      throw ArgumentError('Invalid awake duration.');
    }
    final roundedInBed = (inBedMs + 30000) ~/ 60000;
    final duration = roundedInBed - awakeDurationMinutes;
    if (duration < minSleepMinutes || duration > maxSleepMinutes) {
      throw ArgumentError(
        'Sleep duration must be between $minSleepMinutes and $maxSleepMinutes minutes.',
      );
    }
    return duration;
  }

  /// Validates a daily sleep target in minutes.
  static String? validateGoalMinutes(int? minutes) {
    if (minutes == null ||
        minutes < minGoalMinutes ||
        minutes > maxGoalMinutes) {
      return 'Daily sleep target must be between 1 and 24 hours.';
    }
    return null;
  }

  /// Formats minutes as `Xh Ym` or `Ym`.
  static String formatDuration(int minutes) {
    final safe = minutes < 0 ? 0 : minutes;
    final hours = safe ~/ 60;
    final mins = safe % 60;
    if (hours == 0) return '${mins}m';
    return '${hours}h ${mins}m';
  }

  /// Sums sleep minutes across records without double-counting overlapping
  /// `[bedtime, wakeUpTime]` intervals.
  static int calculateNonOverlappingMinutes(List<SleepRecord> records) {
    if (records.isEmpty) return 0;
    if (records.length == 1) return records.first.sleepDurationMinutes;

    final sorted = [...records]
      ..sort((a, b) => a.bedtime.compareTo(b.bedtime));

    // Fast path when no sessions overlap.
    var hasOverlap = false;
    for (var i = 1; i < sorted.length; i++) {
      if (sorted[i].bedtime.isBefore(sorted[i - 1].wakeUpTime)) {
        hasOverlap = true;
        break;
      }
    }
    if (!hasOverlap) {
      return sorted.fold<int>(0, (sum, r) => sum + r.sleepDurationMinutes);
    }

    // Merge overlapping intervals and deduct non-overlapping awake minutes
    // proportionally capped to the merged interval span.
    var total = 0;
    var curStart = sorted.first.bedtime;
    var curEnd = sorted.first.wakeUpTime;
    var curAwake = sorted.first.awakeDurationMinutes;

    for (var i = 1; i < sorted.length; i++) {
      final next = sorted[i];
      if (!next.bedtime.isAfter(curEnd)) {
        if (next.wakeUpTime.isAfter(curEnd)) {
          curEnd = next.wakeUpTime;
        }
        if (next.awakeDurationMinutes > curAwake) {
          curAwake = next.awakeDurationMinutes;
        }
      } else {
        final mergedInBed = calculateTimeInBedMinutes(curStart, curEnd);
        final net = (mergedInBed - curAwake).clamp(0, maxSleepMinutes);
        total += net;
        curStart = next.bedtime;
        curEnd = next.wakeUpTime;
        curAwake = next.awakeDurationMinutes;
      }
    }
    final mergedInBed = calculateTimeInBedMinutes(curStart, curEnd);
    total += (mergedInBed - curAwake).clamp(0, maxSleepMinutes);
    return total;
  }

  /// Builds a daily summary for [date] (`YYYY-MM-DD`).
  static SleepDailySummary summarizeDate({
    required String date,
    required List<SleepRecord> allRecords,
    int? targetMinutes,
  }) {
    final dayRecords =
        allRecords.where((r) => r.sleepDate == date).toList()
          ..sort((a, b) => b.wakeUpTime.compareTo(a.wakeUpTime));
    final total = calculateNonOverlappingMinutes(dayRecords);
    return SleepDailySummary(
      date: date,
      totalMinutes: total,
      sessionCount: dayRecords.length,
      records: dayRecords,
      targetMinutes: targetMinutes,
    );
  }

  /// Computes analytics across [records]. The average denominator is the count
  /// of distinct dates that have at least one recorded sleep session.
  static SleepAnalyticsSummary summarizeAnalytics(List<SleepRecord> records) {
    if (records.isEmpty) {
      return const SleepAnalyticsSummary(
        recordCount: 0,
        recordedDayCount: 0,
        totalMinutes: 0,
        averageDailyMinutes: null,
        longestMinutes: null,
        shortestMinutes: null,
        averageQuality: null,
        dailyTotals: {},
      );
    }

    final byDate = <String, List<SleepRecord>>{};
    int? longest;
    int? shortest;
    var qualitySum = 0;
    var qualityCount = 0;

    for (final r in records) {
      byDate.putIfAbsent(r.sleepDate, () => []).add(r);
      if (longest == null || r.sleepDurationMinutes > longest) {
        longest = r.sleepDurationMinutes;
      }
      if (shortest == null || r.sleepDurationMinutes < shortest) {
        shortest = r.sleepDurationMinutes;
      }
      if (r.sleepQuality != null) {
        qualitySum += r.sleepQuality!;
        qualityCount++;
      }
    }

    final dailyTotals = <String, int>{};
    var totalMinutes = 0;
    for (final entry in byDate.entries) {
      final dayMinutes = calculateNonOverlappingMinutes(entry.value);
      dailyTotals[entry.key] = dayMinutes;
      totalMinutes += dayMinutes;
    }

    final dayCount = dailyTotals.length;
    return SleepAnalyticsSummary(
      recordCount: records.length,
      recordedDayCount: dayCount,
      totalMinutes: totalMinutes,
      averageDailyMinutes: dayCount > 0 ? totalMinutes / dayCount : null,
      longestMinutes: longest,
      shortestMinutes: shortest,
      averageQuality: qualityCount > 0 ? qualitySum / qualityCount : null,
      dailyTotals: dailyTotals,
    );
  }
}

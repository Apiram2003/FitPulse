import '../../../core/utils/date_time_utils.dart';
import '../../goals/models/fitness_goal.dart';
import '../../health/models/bmi_calculator.dart';
import '../../health/models/sleep_calculator.dart';
import '../../health/models/sleep_record.dart';
import '../../health/models/water_record.dart';
import '../../health/models/weight_record.dart';
import '../../nutrition/models/meal_record.dart';
import '../../workout/models/workout_session.dart';

enum AnalyticsPeriod {
  days7('7D', 7),
  days30('30D', 30),
  days90('90D', 90),
  custom('Custom', 0);

  const AnalyticsPeriod(this.label, this.days);
  final String label;
  final int days;
}

class AnalyticsDateRange {
  const AnalyticsDateRange({
    required this.period,
    required this.startDate,
    required this.endDate,
    required this.dayCount,
  });

  final AnalyticsPeriod period;
  final String startDate;
  final String endDate;
  final int dayCount;

  static AnalyticsDateRange fromPeriod(
    AnalyticsPeriod period, {
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final days = period.days > 0 ? period.days : 7;
    final start = today.subtract(Duration(days: days - 1));
    return AnalyticsDateRange(
      period: period,
      startDate: FitPulseDateTime.formatLocalDate(start),
      endDate: FitPulseDateTime.formatLocalDate(today),
      dayCount: days,
    );
  }

  static String? validateCustomRange({
    required DateTime start,
    required DateTime end,
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    if (e.isBefore(s)) {
      return 'End date cannot be earlier than start date.';
    }
    if (e.isAfter(today)) {
      return 'End date cannot be in the future.';
    }
    final count = e.difference(s).inDays + 1;
    if (count > 366) {
      return 'Custom range cannot exceed 366 days.';
    }
    return null;
  }

  static AnalyticsDateRange custom({
    required DateTime start,
    required DateTime end,
  }) {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    return AnalyticsDateRange(
      period: AnalyticsPeriod.custom,
      startDate: FitPulseDateTime.formatLocalDate(s),
      endDate: FitPulseDateTime.formatLocalDate(e),
      dayCount: e.difference(s).inDays + 1,
    );
  }

  AnalyticsDateRange previousComparableRange() {
    final s = FitPulseDateTime.tryParseLocalDate(startDate) ?? DateTime.now();
    final prevEnd = s.subtract(const Duration(days: 1));
    final prevStart = prevEnd.subtract(Duration(days: dayCount - 1));
    return AnalyticsDateRange(
      period: period,
      startDate: FitPulseDateTime.formatLocalDate(prevStart),
      endDate: FitPulseDateTime.formatLocalDate(prevEnd),
      dayCount: dayCount,
    );
  }
}

class WorkoutAnalyticsSummary {
  const WorkoutAnalyticsSummary({
    required this.completedCount,
    required this.partiallyCompletedCount,
    required this.totalDurationMinutes,
    required this.averageDurationMinutes,
    required this.weeklyFrequency,
    required this.totalExercisesCompleted,
    required this.strengthVolumeKg,
    required this.personalBestWeightKg,
    required this.personalBestExerciseName,
    required this.dailyDurationSeries,
  });

  final int completedCount;
  final int partiallyCompletedCount;
  final int totalDurationMinutes;
  final double? averageDurationMinutes;
  final double weeklyFrequency;
  final int totalExercisesCompleted;
  final double strengthVolumeKg;
  final double? personalBestWeightKg;
  final String? personalBestExerciseName;
  final Map<String, int?> dailyDurationSeries;
}

class NutritionAnalyticsSummary {
  const NutritionAnalyticsSummary({
    required this.loggedDayCount,
    required this.mealCount,
    required this.totalCalories,
    required this.averageDailyCalories,
    required this.totalProteinG,
    required this.totalCarbsG,
    required this.totalFatG,
    required this.totalFibreG,
    required this.macroEnergyKcal,
    required this.calorieTarget,
    required this.dailyCalorieSeries,
  });

  final int loggedDayCount;
  final int mealCount;
  final double totalCalories;
  final double? averageDailyCalories;
  final double totalProteinG;
  final double totalCarbsG;
  final double totalFatG;
  final double? totalFibreG;
  final double macroEnergyKcal;
  final double? calorieTarget;
  final Map<String, double?> dailyCalorieSeries;
}

class WeightTrendPoint {
  const WeightTrendPoint({
    required this.date,
    required this.weightKg,
    required this.bmi,
    required this.bmiCategory,
  });

  final String date;
  final double weightKg;
  final double? bmi;
  final String? bmiCategory;
}

class WeightAnalyticsSummary {
  const WeightAnalyticsSummary({
    required this.recordCount,
    required this.startingWeightKg,
    required this.latestWeightKg,
    required this.weightChangeKg,
    required this.latestBmi,
    required this.latestBmiCategory,
    required this.weightTargetKg,
    required this.trendPoints,
  });

  final int recordCount;
  final double? startingWeightKg;
  final double? latestWeightKg;
  final double? weightChangeKg;
  final double? latestBmi;
  final String? latestBmiCategory;
  final double? weightTargetKg;
  final List<WeightTrendPoint> trendPoints;
}

class WaterAnalyticsSummary {
  const WaterAnalyticsSummary({
    required this.loggedDayCount,
    required this.totalMl,
    required this.averageDailyMl,
    required this.currentTargetMl,
    required this.achievedSnapshotDays,
    required this.dailySeries,
  });

  final int loggedDayCount;
  final int totalMl;
  final double? averageDailyMl;
  final int? currentTargetMl;
  final int? achievedSnapshotDays;
  final Map<String, int?> dailySeries;
}

class SleepAnalyticsPeriodSummary {
  const SleepAnalyticsPeriodSummary({
    required this.recordedDayCount,
    required this.totalMinutes,
    required this.averageDailyMinutes,
    required this.averageQuality,
    required this.currentTargetMinutes,
    required this.achievedSnapshotDays,
    required this.dailySeries,
  });

  final int recordedDayCount;
  final int totalMinutes;
  final double? averageDailyMinutes;
  final double? averageQuality;
  final int? currentTargetMinutes;
  final int? achievedSnapshotDays;
  final Map<String, int?> dailySeries;
}

class GoalAnalyticsSummary {
  const GoalAnalyticsSummary({
    required this.snapshotCount,
    required this.achievedCount,
    required this.notAchievedCount,
    required this.inProgressCount,
    required this.notApplicableCount,
    required this.dailyProgressByDate,
    required this.filteredSnapshots,
  });

  final int snapshotCount;
  final int achievedCount;
  final int notAchievedCount;
  final int inProgressCount;
  final int notApplicableCount;
  final Map<String, double?> dailyProgressByDate;
  final List<GoalHistoryEntry> filteredSnapshots;
}

class PeriodComparisonItem {
  const PeriodComparisonItem({
    required this.label,
    required this.summaryText,
    required this.hasSufficientData,
  });

  final String label;
  final String summaryText;
  final bool hasSufficientData;
}

/// Reusable report-data structure prepared for future M08.3 PDF export.
class ProgressReportData {
  const ProgressReportData({
    required this.range,
    required this.generatedAt,
    required this.accountLabel,
    required this.isGuest,
    required this.isCachedIncomplete,
    required this.workout,
    required this.nutrition,
    required this.weight,
    required this.water,
    required this.sleep,
    required this.goals,
    required this.comparisons,
    required this.disclaimers,
  });

  final AnalyticsDateRange range;
  final DateTime generatedAt;
  final String accountLabel;
  final bool isGuest;
  final bool isCachedIncomplete;
  final WorkoutAnalyticsSummary workout;
  final NutritionAnalyticsSummary nutrition;
  final WeightAnalyticsSummary weight;
  final WaterAnalyticsSummary water;
  final SleepAnalyticsPeriodSummary sleep;
  final GoalAnalyticsSummary goals;
  final List<PeriodComparisonItem> comparisons;
  final List<String> disclaimers;
}

/// Pure, reusable calculation engine for M08.1 Analytics and Progress Reports.
abstract final class AnalyticsEngine {
  static bool _inRange(String date, AnalyticsDateRange range) =>
      date.compareTo(range.startDate) >= 0 &&
      date.compareTo(range.endDate) <= 0;

  static List<String> _dateKeys(AnalyticsDateRange range) {
    final s = FitPulseDateTime.tryParseLocalDate(range.startDate);
    if (s == null) return const [];
    return [
      for (var i = 0; i < range.dayCount; i++)
        FitPulseDateTime.formatLocalDate(s.add(Duration(days: i))),
    ];
  }

  static WorkoutAnalyticsSummary computeWorkout({
    required AnalyticsDateRange range,
    required List<WorkoutSession> sessions,
  }) {
    final keys = _dateKeys(range);
    final daily = <String, int?>{for (final k in keys) k: null};
    var completed = 0;
    var partial = 0;
    var totalMin = 0;
    var totalEx = 0;
    var strengthVol = 0.0;
    double? bestWeight;
    String? bestExercise;

    for (final s in sessions) {
      final d = FitPulseDateTime.formatLocalDate(s.completedAt ?? s.startedAt);
      if (!_inRange(d, range)) continue;
      if (s.status == 'partially_completed') {
        partial++;
        continue;
      }
      if (s.status != 'completed') continue;

      completed++;
      final mins = (s.durationSeconds / 60).round();
      totalMin += mins;
      totalEx += s.completedExercises;
      daily[d] = (daily[d] ?? 0) + mins;

      for (final ex in s.exerciseRecords) {
        if (ex.trackingType == 'strength' || ex.trackingType == 'reps_weight') {
          for (final setRec in ex.setRecords) {
            if (!setRec.completed) continue;
            final reps = setRec.reps;
            final wt = setRec.weightKg;
            if (reps != null && reps > 0 && wt != null && wt > 0) {
              strengthVol += reps * wt;
              if (bestWeight == null || wt > bestWeight) {
                bestWeight = wt;
                bestExercise = ex.name;
              }
            }
          }
        }
      }
    }

    final weeks = range.dayCount / 7.0;
    return WorkoutAnalyticsSummary(
      completedCount: completed,
      partiallyCompletedCount: partial,
      totalDurationMinutes: totalMin,
      averageDurationMinutes: completed > 0 ? totalMin / completed : null,
      weeklyFrequency: weeks > 0 ? completed / weeks : 0.0,
      totalExercisesCompleted: totalEx,
      strengthVolumeKg: strengthVol,
      personalBestWeightKg: bestWeight,
      personalBestExerciseName: bestExercise,
      dailyDurationSeries: daily,
    );
  }

  static NutritionAnalyticsSummary computeNutrition({
    required AnalyticsDateRange range,
    required List<MealRecord> meals,
    double? calorieTarget,
  }) {
    final keys = _dateKeys(range);
    final daily = <String, double?>{for (final k in keys) k: null};
    var mealCount = 0;
    var cal = 0.0;
    var prot = 0.0;
    var carb = 0.0;
    var fat = 0.0;
    var fibre = 0.0;
    var hasFibre = false;

    for (final m in meals) {
      if (!_inRange(m.mealDate, range)) continue;
      mealCount++;
      cal += m.totalCalories;
      prot += m.totalProtein;
      carb += m.totalCarbohydrates;
      fat += m.totalFat;
      if (m.totalFibre != null) {
        fibre += m.totalFibre!;
        hasFibre = true;
      }
      daily[m.mealDate] = (daily[m.mealDate] ?? 0.0) + m.totalCalories;
    }

    final loggedDays = daily.values.whereType<double>().length;
    final macroEnergy = (prot * 4.0) + (carb * 4.0) + (fat * 9.0);
    return NutritionAnalyticsSummary(
      loggedDayCount: loggedDays,
      mealCount: mealCount,
      totalCalories: cal,
      averageDailyCalories: loggedDays > 0 ? cal / loggedDays : null,
      totalProteinG: prot,
      totalCarbsG: carb,
      totalFatG: fat,
      totalFibreG: hasFibre ? fibre : null,
      macroEnergyKcal: macroEnergy,
      calorieTarget: calorieTarget,
      dailyCalorieSeries: daily,
    );
  }

  static WeightAnalyticsSummary computeWeight({
    required AnalyticsDateRange range,
    required List<WeightRecord> weights,
    double? profileHeightCm,
    double? weightTargetKg,
  }) {
    final filtered =
        weights.where((w) => _inRange(w.recordDate, range)).toList()
          ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
    if (filtered.isEmpty) {
      return WeightAnalyticsSummary(
        recordCount: 0,
        startingWeightKg: null,
        latestWeightKg: null,
        weightChangeKg: null,
        latestBmi: null,
        latestBmiCategory: null,
        weightTargetKg: weightTargetKg,
        trendPoints: const [],
      );
    }

    final points = filtered.map((w) {
      final h = w.heightCmSnapshot ?? profileHeightCm;
      final bmiRes = BmiCalculator.calculate(
        weightKg: w.weightKg,
        heightCm: h,
      );
      return WeightTrendPoint(
        date: w.recordDate,
        weightKg: w.weightKg,
        bmi: bmiRes?.bmi,
        bmiCategory: bmiRes?.classification.label,
      );
    }).toList();

    final first = points.first;
    final last = points.last;
    return WeightAnalyticsSummary(
      recordCount: points.length,
      startingWeightKg: first.weightKg,
      latestWeightKg: last.weightKg,
      weightChangeKg: points.length >= 2
          ? (last.weightKg - first.weightKg)
          : null,
      latestBmi: last.bmi,
      latestBmiCategory: last.bmiCategory,
      weightTargetKg: weightTargetKg,
      trendPoints: points,
    );
  }

  static WaterAnalyticsSummary computeWater({
    required AnalyticsDateRange range,
    required List<WaterRecord> waters,
    int? currentTargetMl,
    List<GoalHistoryEntry> history = const [],
  }) {
    final keys = _dateKeys(range);
    final daily = <String, int?>{for (final k in keys) k: null};
    var total = 0;

    for (final w in waters) {
      if (!_inRange(w.recordDate, range)) continue;
      total += w.quantityMl;
      daily[w.recordDate] = (daily[w.recordDate] ?? 0) + w.quantityMl;
    }

    final loggedDays = daily.values.whereType<int>().length;
    final waterSnaps = history
        .where(
          (h) =>
              h.goalId == 'goal_daily_water' && _inRange(h.recordDate, range),
        )
        .toList();
    final achievedDays = waterSnaps.isEmpty
        ? null
        : waterSnaps
              .where(
                (h) => h.achievementStatus == GoalAchievementStatus.achieved,
              )
              .length;

    return WaterAnalyticsSummary(
      loggedDayCount: loggedDays,
      totalMl: total,
      averageDailyMl: loggedDays > 0 ? total / loggedDays : null,
      currentTargetMl: currentTargetMl,
      achievedSnapshotDays: achievedDays,
      dailySeries: daily,
    );
  }

  static SleepAnalyticsPeriodSummary computeSleep({
    required AnalyticsDateRange range,
    required List<SleepRecord> sleeps,
    int? currentTargetMinutes,
    List<GoalHistoryEntry> history = const [],
  }) {
    final keys = _dateKeys(range);
    final byDate = <String, List<SleepRecord>>{};
    var qSum = 0;
    var qCount = 0;

    for (final s in sleeps) {
      if (!_inRange(s.sleepDate, range)) continue;
      byDate.putIfAbsent(s.sleepDate, () => []).add(s);
      if (s.sleepQuality != null) {
        qSum += s.sleepQuality!;
        qCount++;
      }
    }

    final daily = <String, int?>{for (final k in keys) k: null};
    var total = 0;
    for (final e in byDate.entries) {
      final mins = SleepCalculator.calculateNonOverlappingMinutes(e.value);
      daily[e.key] = mins;
      total += mins;
    }

    final recordedDays = byDate.length;
    final sleepSnaps = history
        .where(
          (h) =>
              h.goalId == 'goal_daily_sleep' && _inRange(h.recordDate, range),
        )
        .toList();
    final achievedDays = sleepSnaps.isEmpty
        ? null
        : sleepSnaps
              .where(
                (h) => h.achievementStatus == GoalAchievementStatus.achieved,
              )
              .length;

    return SleepAnalyticsPeriodSummary(
      recordedDayCount: recordedDays,
      totalMinutes: total,
      averageDailyMinutes: recordedDays > 0 ? total / recordedDays : null,
      averageQuality: qCount > 0 ? qSum / qCount : null,
      currentTargetMinutes: currentTargetMinutes,
      achievedSnapshotDays: achievedDays,
      dailySeries: daily,
    );
  }

  static GoalAnalyticsSummary computeGoals({
    required AnalyticsDateRange range,
    required List<GoalHistoryEntry> history,
    required List<FitnessGoal> goals,
    GoalCategory? categoryFilter,
  }) {
    final goalsById = {for (final g in goals) g.goalId: g};
    final filtered = history.where((h) {
      if (!_inRange(h.recordDate, range)) return false;
      if (categoryFilter == null) return true;
      return goalsById[h.goalId]?.category == categoryFilter;
    }).toList();

    var achieved = 0;
    var notAchieved = 0;
    var inProgress = 0;
    var notApplicable = 0;
    final byDate = <String, List<GoalHistoryEntry>>{};

    for (final h in filtered) {
      byDate.putIfAbsent(h.recordDate, () => []).add(h);
      switch (h.achievementStatus) {
        case GoalAchievementStatus.achieved:
          achieved++;
        case GoalAchievementStatus.notAchieved:
          notAchieved++;
        case GoalAchievementStatus.inProgress:
          inProgress++;
        case GoalAchievementStatus.notApplicable:
          notApplicable++;
      }
    }

    final keys = _dateKeys(range);
    final dailyPct = <String, double?>{for (final k in keys) k: null};
    for (final e in byDate.entries) {
      final applicable = e.value
          .where(
            (h) => h.achievementStatus != GoalAchievementStatus.notApplicable,
          )
          .toList();
      if (applicable.isNotEmpty) {
        final ok = applicable
            .where((h) => h.achievementStatus == GoalAchievementStatus.achieved)
            .length;
        dailyPct[e.key] = (ok / applicable.length) * 100.0;
      }
    }

    return GoalAnalyticsSummary(
      snapshotCount: filtered.length,
      achievedCount: achieved,
      notAchievedCount: notAchieved,
      inProgressCount: inProgress,
      notApplicableCount: notApplicable,
      dailyProgressByDate: dailyPct,
      filteredSnapshots: filtered,
    );
  }

  static List<PeriodComparisonItem> computeComparisons({
    required WorkoutAnalyticsSummary curWorkout,
    required WorkoutAnalyticsSummary prevWorkout,
    required WaterAnalyticsSummary curWater,
    required WaterAnalyticsSummary prevWater,
    required SleepAnalyticsPeriodSummary curSleep,
    required SleepAnalyticsPeriodSummary prevSleep,
    required WeightAnalyticsSummary curWeight,
  }) {
    final items = <PeriodComparisonItem>[];

    final wDiff = curWorkout.completedCount - prevWorkout.completedCount;
    items.add(
      PeriodComparisonItem(
        label: 'Workout Sessions',
        summaryText: curWorkout.completedCount == 0 && prevWorkout.completedCount == 0
            ? 'No completed workouts in either period'
            : '${curWorkout.completedCount} vs ${prevWorkout.completedCount} previous (${wDiff >= 0 ? '+$wDiff' : '$wDiff'})',
        hasSufficientData:
            curWorkout.completedCount > 0 || prevWorkout.completedCount > 0,
      ),
    );

    if (curWater.averageDailyMl != null && prevWater.averageDailyMl != null) {
      final diff = curWater.averageDailyMl! - prevWater.averageDailyMl!;
      items.add(
        PeriodComparisonItem(
          label: 'Daily Water Avg',
          summaryText:
              '${curWater.averageDailyMl!.round()} ml/day vs ${prevWater.averageDailyMl!.round()} ml/day (${diff >= 0 ? '+${diff.round()}' : '${diff.round()}'} ml)',
          hasSufficientData: true,
        ),
      );
    } else {
      items.add(
        const PeriodComparisonItem(
          label: 'Daily Water Avg',
          summaryText: 'Insufficient data across both periods',
          hasSufficientData: false,
        ),
      );
    }

    if (curSleep.averageDailyMinutes != null &&
        prevSleep.averageDailyMinutes != null) {
      final diff =
          (curSleep.averageDailyMinutes! - prevSleep.averageDailyMinutes!)
              .round();
      items.add(
        PeriodComparisonItem(
          label: 'Daily Sleep Avg',
          summaryText:
              '${SleepCalculator.formatDuration(curSleep.averageDailyMinutes!.round())} vs ${SleepCalculator.formatDuration(prevSleep.averageDailyMinutes!.round())} (${diff >= 0 ? '+${diff}m' : '${diff}m'})',
          hasSufficientData: true,
        ),
      );
    } else {
      items.add(
        const PeriodComparisonItem(
          label: 'Daily Sleep Avg',
          summaryText: 'Insufficient data across both periods',
          hasSufficientData: false,
        ),
      );
    }

    if (curWeight.weightChangeKg != null) {
      final ch = curWeight.weightChangeKg!;
      items.add(
        PeriodComparisonItem(
          label: 'Period Weight Change',
          summaryText:
              '${ch >= 0 ? '+' : ''}${ch.toStringAsFixed(1)} kg (${curWeight.startingWeightKg!.toStringAsFixed(1)} -> ${curWeight.latestWeightKg!.toStringAsFixed(1)} kg)',
          hasSufficientData: true,
        ),
      );
    } else {
      items.add(
        const PeriodComparisonItem(
          label: 'Period Weight Change',
          summaryText: 'Need at least 2 weight records in period',
          hasSufficientData: false,
        ),
      );
    }

    return items;
  }

  static ProgressReportData buildReportData({
    required AnalyticsDateRange range,
    required String accountLabel,
    required bool isGuest,
    required bool isCachedIncomplete,
    required List<WorkoutSession> sessions,
    required List<MealRecord> meals,
    required List<WeightRecord> weights,
    required List<WaterRecord> waters,
    required List<SleepRecord> sleeps,
    required List<FitnessGoal> goals,
    required List<GoalHistoryEntry> history,
    double? profileHeightCm,
    double? calorieTarget,
    double? weightTargetKg,
    int? waterTargetMl,
    int? sleepTargetMinutes,
    GoalCategory? goalCategoryFilter,
  }) {
    final prevRange = range.previousComparableRange();
    final curWorkout = computeWorkout(range: range, sessions: sessions);
    final prevWorkout = computeWorkout(range: prevRange, sessions: sessions);
    final curNutrition = computeNutrition(
      range: range,
      meals: meals,
      calorieTarget: calorieTarget,
    );
    final curWeight = computeWeight(
      range: range,
      weights: weights,
      profileHeightCm: profileHeightCm,
      weightTargetKg: weightTargetKg,
    );
    final curWater = computeWater(
      range: range,
      waters: waters,
      currentTargetMl: waterTargetMl,
      history: history,
    );
    final prevWater = computeWater(
      range: prevRange,
      waters: waters,
      currentTargetMl: waterTargetMl,
      history: history,
    );
    final curSleep = computeSleep(
      range: range,
      sleeps: sleeps,
      currentTargetMinutes: sleepTargetMinutes,
      history: history,
    );
    final prevSleep = computeSleep(
      range: prevRange,
      sleeps: sleeps,
      currentTargetMinutes: sleepTargetMinutes,
      history: history,
    );
    final goalSummary = computeGoals(
      range: range,
      history: history,
      goals: goals,
      categoryFilter: goalCategoryFilter,
    );
    final comparisons = computeComparisons(
      curWorkout: curWorkout,
      prevWorkout: prevWorkout,
      curWater: curWater,
      prevWater: prevWater,
      curSleep: curSleep,
      prevSleep: prevSleep,
      curWeight: curWeight,
    );

    return ProgressReportData(
      range: range,
      generatedAt: DateTime.now(),
      accountLabel: accountLabel,
      isGuest: isGuest,
      isCachedIncomplete: isCachedIncomplete,
      workout: curWorkout,
      nutrition: curNutrition,
      weight: curWeight,
      water: curWater,
      sleep: curSleep,
      goals: goalSummary,
      comparisons: comparisons,
      disclaimers: const [
        BmiCalculator.disclaimer,
        'Nutrition and macro energy estimates (4/4/9 kcal/g) are informational only, not medical advice.',
        'Self-reported sleep quality and wellness targets are not medical sleep-stage measurements.',
        'Goal history snapshots are client-calculated from recorded module data.',
      ],
    );
  }
}

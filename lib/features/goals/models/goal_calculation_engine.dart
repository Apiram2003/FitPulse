import '../../health/models/sleep_calculator.dart';
import '../../health/models/sleep_record.dart';
import '../../health/models/water_record.dart';
import '../../health/models/weight_record.dart';
import '../../nutrition/models/meal_record.dart';
import '../../workout/models/workout_session.dart';
import '../../../core/utils/date_time_utils.dart';
import 'fitness_goal.dart';

/// Evaluation result for a single [FitnessGoal] on a given date.
class GoalProgressResult {
  const GoalProgressResult({
    required this.goal,
    required this.date,
    required this.hasData,
    required this.actualValue,
    required this.remainingAmount,
    required this.rawProgressPercentage,
    required this.clampedProgress,
    required this.status,
  });

  final FitnessGoal goal;
  final String date;
  final bool hasData;
  final double? actualValue;
  final double? remainingAmount;
  final double? rawProgressPercentage;
  final double clampedProgress;
  final GoalAchievementStatus status;

  bool get isAchieved => status == GoalAchievementStatus.achieved;
}

/// Per-category status for the signature Daily Goal Progress feature.
class DailyCategoryProgress {
  const DailyCategoryProgress({
    required this.category,
    required this.isApplicable,
    required this.isAchieved,
    required this.isRestDay,
    required this.hasData,
    required this.goals,
    required this.results,
  });

  final GoalCategory category;
  final bool isApplicable;
  final bool isAchieved;
  final bool isRestDay;
  final bool hasData;
  final List<FitnessGoal> goals;
  final List<GoalProgressResult> results;
}

/// Overall Daily Goal Progress summary across Workout, Nutrition, Hydration,
/// and Sleep.
class DailyGoalProgressSummary {
  const DailyGoalProgressSummary({
    required this.date,
    required this.achievedCategories,
    required this.applicableCategories,
    required this.percentage,
    required this.categories,
  });

  final String date;
  final int achievedCategories;
  final int applicableCategories;
  final double? percentage;
  final Map<GoalCategory, DailyCategoryProgress> categories;

  bool get hasApplicableGoals => applicableCategories > 0;
}

/// Central, independently tested calculation engine for M07.7 Fitness Goals
/// and Daily Goal Progress.
abstract final class GoalCalculationEngine {
  static const double _eps = 1e-6;
  static const List<GoalCategory> dailyCategories = [
    GoalCategory.workout,
    GoalCategory.nutrition,
    GoalCategory.hydration,
    GoalCategory.sleep,
  ];

  static const Map<int, String> _weekdayNames = {
    DateTime.monday: 'mon',
    DateTime.tuesday: 'tue',
    DateTime.wednesday: 'wed',
    DateTime.thursday: 'thu',
    DateTime.friday: 'fri',
    DateTime.saturday: 'sat',
    DateTime.sunday: 'sun',
  };

  /// Returns whether [goal] is active and effective on [date] (`YYYY-MM-DD`).
  static bool isGoalEffectiveOnDate(FitnessGoal goal, String date) {
    if (goal.status != GoalStatus.active) return false;
    if (goal.startDate.isNotEmpty && date.compareTo(goal.startDate) < 0) {
      return false;
    }
    if (goal.endDate != null &&
        goal.endDate!.isNotEmpty &&
        date.compareTo(goal.endDate!) > 0) {
      return false;
    }
    return true;
  }

  /// Returns `true` if [preferredWorkoutDays] is configured and [date] is not
  /// one of the user's scheduled workout days.
  static bool isWorkoutRestDay(
    String date,
    List<String>? preferredWorkoutDays,
  ) {
    if (preferredWorkoutDays == null || preferredWorkoutDays.isEmpty) {
      return false;
    }
    final parsed = FitPulseDateTime.tryParseLocalDate(date);
    if (parsed == null) return false;
    final dayCode = _weekdayNames[parsed.weekday];
    if (dayCode == null) return false;
    return !preferredWorkoutDays.contains(dayCode);
  }

  /// Evaluates a single [goal] against actual module records as of [date].
  static GoalProgressResult evaluateGoal({
    required FitnessGoal goal,
    required String date,
    List<WorkoutSession> workouts = const [],
    List<MealRecord> meals = const [],
    List<WaterRecord> waters = const [],
    List<SleepRecord> sleeps = const [],
    List<WeightRecord> weights = const [],
  }) {
    if (goal.status == GoalStatus.paused) {
      return GoalProgressResult(
        goal: goal,
        date: date,
        hasData: false,
        actualValue: null,
        remainingAmount: null,
        rawProgressPercentage: null,
        clampedProgress: 0.0,
        status: GoalAchievementStatus.notApplicable,
      );
    }

    if (goal.status == GoalStatus.active && !isGoalEffectiveOnDate(goal, date)) {
      return GoalProgressResult(
        goal: goal,
        date: date,
        hasData: false,
        actualValue: null,
        remainingAmount: null,
        rawProgressPercentage: null,
        clampedProgress: 0.0,
        status: GoalAchievementStatus.notApplicable,
      );
    }

    final windowStart = _windowStartDate(goal, date);
    final extracted = _extractActual(
      goal: goal,
      windowStart: windowStart,
      windowEnd: date,
      workouts: workouts,
      meals: meals,
      waters: waters,
      sleeps: sleeps,
      weights: weights,
    );

    if (!extracted.hasData || extracted.value == null) {
      return GoalProgressResult(
        goal: goal,
        date: date,
        hasData: false,
        actualValue: null,
        remainingAmount: _initialRemaining(goal),
        rawProgressPercentage: 0.0,
        clampedProgress: 0.0,
        status: GoalAchievementStatus.notAchieved,
      );
    }

    final actual = extracted.value!;
    return _compareValue(goal: goal, date: date, actual: actual);
  }

  static String _windowStartDate(FitnessGoal goal, String date) {
    final parsed = FitPulseDateTime.tryParseLocalDate(date);
    if (parsed == null) return date;
    switch (goal.frequency) {
      case GoalFrequency.daily:
        return date;
      case GoalFrequency.weekly:
        final start = parsed.subtract(const Duration(days: 6));
        return FitPulseDateTime.formatLocalDate(start);
      case GoalFrequency.longTerm:
        return goal.startDate.isNotEmpty ? goal.startDate : date;
    }
  }

  static bool _inDateWindow(String recordDate, String start, String end) =>
      recordDate.compareTo(start) >= 0 && recordDate.compareTo(end) <= 0;

  static ({bool hasData, double? value}) _extractActual({
    required FitnessGoal goal,
    required String windowStart,
    required String windowEnd,
    required List<WorkoutSession> workouts,
    required List<MealRecord> meals,
    required List<WaterRecord> waters,
    required List<SleepRecord> sleeps,
    required List<WeightRecord> weights,
  }) {
    switch (goal.metricType) {
      case GoalMetricType.workoutCount:
      case GoalMetricType.workoutDurationMinutes:
        // Only fully completed workout sessions count (exclude cancelled,
        // skipped, in_progress, and partially_completed sessions).
        final eligible = workouts.where((w) {
          if (w.status != 'completed') return false;
          final d = FitPulseDateTime.formatLocalDate(w.completedAt ?? w.startedAt);
          return _inDateWindow(d, windowStart, windowEnd);
        }).toList();
        if (eligible.isEmpty) return (hasData: false, value: null);
        if (goal.metricType == GoalMetricType.workoutCount) {
          return (hasData: true, value: eligible.length.toDouble());
        }
        final mins = eligible.fold<double>(
          0.0,
          (sum, w) => sum + (w.durationSeconds / 60.0),
        );
        return (hasData: true, value: mins);

      case GoalMetricType.calories:
      case GoalMetricType.proteinG:
      case GoalMetricType.carbohydratesG:
      case GoalMetricType.fatG:
      case GoalMetricType.fibreG:
        final eligible = meals
            .where((m) => _inDateWindow(m.mealDate, windowStart, windowEnd))
            .toList();
        if (eligible.isEmpty) return (hasData: false, value: null);
        if (goal.metricType == GoalMetricType.fibreG) {
          final withFibre = eligible
              .where((m) => m.totalFibre != null)
              .toList();
          if (withFibre.isEmpty) return (hasData: false, value: null);
          final sum = withFibre.fold<double>(
            0.0,
            (s, m) => s + (m.totalFibre ?? 0.0),
          );
          return (hasData: true, value: sum);
        }
        final sum = eligible.fold<double>(0.0, (s, m) {
          switch (goal.metricType) {
            case GoalMetricType.calories:
              return s + m.totalCalories;
            case GoalMetricType.proteinG:
              return s + m.totalProtein;
            case GoalMetricType.carbohydratesG:
              return s + m.totalCarbohydrates;
            case GoalMetricType.fatG:
              return s + m.totalFat;
            default:
              return s;
          }
        });
        return (hasData: true, value: sum);

      case GoalMetricType.waterMl:
        final eligible = waters
            .where((w) => _inDateWindow(w.recordDate, windowStart, windowEnd))
            .toList();
        if (eligible.isEmpty) return (hasData: false, value: null);
        final sum = eligible.fold<int>(0, (s, w) => s + w.quantityMl);
        return (hasData: true, value: sum.toDouble());

      case GoalMetricType.sleepMinutes:
        final eligible = sleeps
            .where((s) => _inDateWindow(s.sleepDate, windowStart, windowEnd))
            .toList();
        if (eligible.isEmpty) return (hasData: false, value: null);
        final byDate = <String, List<SleepRecord>>{};
        for (final s in eligible) {
          byDate.putIfAbsent(s.sleepDate, () => []).add(s);
        }
        var total = 0;
        for (final list in byDate.values) {
          total += SleepCalculator.calculateNonOverlappingMinutes(list);
        }
        return (hasData: true, value: total.toDouble());

      case GoalMetricType.weightKg:
        final eligible =
            weights
                .where((w) => w.recordDate.compareTo(windowEnd) <= 0)
                .toList()
              ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
        if (eligible.isEmpty) return (hasData: false, value: null);
        return (hasData: true, value: eligible.first.weightKg);
    }
  }

  static double? _initialRemaining(FitnessGoal goal) {
    if (goal.comparisonType == GoalComparisonType.range) {
      return goal.minimumTarget;
    }
    return goal.targetValue;
  }

  static GoalProgressResult _compareValue({
    required FitnessGoal goal,
    required String date,
    required double actual,
  }) {
    switch (goal.comparisonType) {
      case GoalComparisonType.minimum:
        final target = goal.targetValue ?? 0.0;
        final achieved = target > 0 && actual >= target - _eps;
        final pct = target > 0 ? (actual / target) * 100.0 : 0.0;
        final rem = (target - actual) > 0 ? (target - actual) : 0.0;
        return GoalProgressResult(
          goal: goal,
          date: date,
          hasData: true,
          actualValue: actual,
          remainingAmount: rem,
          rawProgressPercentage: pct,
          clampedProgress: (pct / 100.0).clamp(0.0, 1.0),
          status: achieved
              ? GoalAchievementStatus.achieved
              : GoalAchievementStatus.inProgress,
        );

      case GoalComparisonType.maximum:
        final target = goal.targetValue ?? 0.0;
        final achieved = target > 0 && actual <= target + _eps;
        final pct = achieved
            ? 100.0
            : (actual > 0 ? (target / actual) * 100.0 : 0.0);
        final rem = (target - actual) > 0 ? (target - actual) : 0.0;
        return GoalProgressResult(
          goal: goal,
          date: date,
          hasData: true,
          actualValue: actual,
          remainingAmount: rem,
          rawProgressPercentage: pct,
          clampedProgress: (pct / 100.0).clamp(0.0, 1.0),
          status: achieved
              ? GoalAchievementStatus.achieved
              : GoalAchievementStatus.notAchieved,
        );

      case GoalComparisonType.target:
        final target = goal.targetValue ?? 0.0;
        if (goal.metricType == GoalMetricType.weightKg) {
          final start = goal.startingValue;
          final diff = (actual - target).abs();
          final bool achieved;
          final double pct;
          if (start == null || (start - target).abs() <= _eps) {
            achieved = diff <= 0.1 + _eps;
            pct = achieved ? 100.0 : 0.0;
          } else if (target < start) {
            achieved = actual <= target + 0.1 + _eps;
            pct = ((start - actual) / (start - target)) * 100.0;
          } else {
            achieved = actual >= target - 0.1 - _eps;
            pct = ((actual - start) / (target - start)) * 100.0;
          }
          return GoalProgressResult(
            goal: goal,
            date: date,
            hasData: true,
            actualValue: actual,
            remainingAmount: diff,
            rawProgressPercentage: pct,
            clampedProgress: (pct / 100.0).clamp(0.0, 1.0),
            status: achieved
                ? GoalAchievementStatus.achieved
                : GoalAchievementStatus.inProgress,
          );
        }
        final diff = (actual - target).abs();
        final achieved = diff <= _eps;
        final pct = target > 0
            ? (actual <= target
                  ? (actual / target) * 100.0
                  : (target / actual) * 100.0)
            : 0.0;
        return GoalProgressResult(
          goal: goal,
          date: date,
          hasData: true,
          actualValue: actual,
          remainingAmount: diff,
          rawProgressPercentage: pct,
          clampedProgress: (pct / 100.0).clamp(0.0, 1.0),
          status: achieved
              ? GoalAchievementStatus.achieved
              : GoalAchievementStatus.inProgress,
        );

      case GoalComparisonType.range:
        final minT = goal.minimumTarget ?? 0.0;
        final maxT = goal.maximumTarget ?? 0.0;
        final achieved = actual >= minT - _eps && actual <= maxT + _eps;
        final double rem;
        final double pct;
        if (achieved) {
          rem = 0.0;
          pct = 100.0;
        } else if (actual < minT) {
          rem = minT - actual;
          pct = minT > 0 ? (actual / minT) * 100.0 : 0.0;
        } else {
          rem = actual - maxT;
          pct = actual > 0 ? (maxT / actual) * 100.0 : 0.0;
        }
        return GoalProgressResult(
          goal: goal,
          date: date,
          hasData: true,
          actualValue: actual,
          remainingAmount: rem,
          rawProgressPercentage: pct,
          clampedProgress: (pct / 100.0).clamp(0.0, 1.0),
          status: achieved
              ? GoalAchievementStatus.achieved
              : GoalAchievementStatus.inProgress,
        );
    }
  }

  /// Signature Daily Goal Progress algorithm across Workout, Nutrition,
  /// Hydration, and Sleep. Excludes Weight, paused goals, out-of-range goals,
  /// and workout rest days. Returns `percentage: null` (`N/A`) when no
  /// categories are applicable.
  static DailyGoalProgressSummary calculateDailyGoalProgress({
    required String date,
    required List<FitnessGoal> goals,
    List<String>? preferredWorkoutDays,
    List<WorkoutSession> workouts = const [],
    List<MealRecord> meals = const [],
    List<WaterRecord> waters = const [],
    List<SleepRecord> sleeps = const [],
  }) {
    final categoryMap = <GoalCategory, DailyCategoryProgress>{};
    var applicableCount = 0;
    var achievedCount = 0;

    for (final cat in dailyCategories) {
      if (cat == GoalCategory.workout &&
          isWorkoutRestDay(date, preferredWorkoutDays)) {
        categoryMap[cat] = DailyCategoryProgress(
          category: cat,
          isApplicable: false,
          isAchieved: false,
          isRestDay: true,
          hasData: false,
          goals: const [],
          results: const [],
        );
        continue;
      }

      final activeGoals = goals
          .where((g) => g.category == cat && isGoalEffectiveOnDate(g, date))
          .toList();
      if (activeGoals.isEmpty) {
        categoryMap[cat] = DailyCategoryProgress(
          category: cat,
          isApplicable: false,
          isAchieved: false,
          isRestDay: false,
          hasData: false,
          goals: const [],
          results: const [],
        );
        continue;
      }

      final results = activeGoals
          .map(
            (g) => evaluateGoal(
              goal: g,
              date: date,
              workouts: workouts,
              meals: meals,
              waters: waters,
              sleeps: sleeps,
            ),
          )
          .toList();

      final catAchieved = results.every((r) => r.isAchieved);
      final catHasData = results.any((r) => r.hasData);
      applicableCount++;
      if (catAchieved) achievedCount++;

      categoryMap[cat] = DailyCategoryProgress(
        category: cat,
        isApplicable: true,
        isAchieved: catAchieved,
        isRestDay: false,
        hasData: catHasData,
        goals: activeGoals,
        results: results,
      );
    }

    final pct = applicableCount > 0
        ? (achievedCount / applicableCount) * 100.0
        : null;

    return DailyGoalProgressSummary(
      date: date,
      achievedCategories: achievedCount,
      applicableCategories: applicableCount,
      percentage: pct,
      categories: categoryMap,
    );
  }
}

import '../../../core/utils/date_time_utils.dart';
import '../../health/models/bmi_calculator.dart';
import '../../health/models/sleep_calculator.dart';
import '../../health/models/sleep_record.dart';
import '../../health/models/water_record.dart';
import '../../health/models/weight_record.dart';
import '../../nutrition/models/meal_record.dart';
import '../../workout/models/workout_plan.dart';
import '../../workout/models/workout_session.dart';

enum DashboardActivityType {
  workout('Workout'),
  meal('Nutrition'),
  water('Water'),
  sleep('Sleep'),
  weight('Weight');

  const DashboardActivityType(this.label);
  final String label;
}

class DashboardRecentActivityItem {
  const DashboardRecentActivityItem({
    required this.type,
    required this.title,
    required this.valueLabel,
    required this.timestamp,
    required this.date,
  });

  final DashboardActivityType type;
  final String title;
  final String valueLabel;
  final DateTime timestamp;
  final String date;
}

class DashboardWeeklyDay {
  const DashboardWeeklyDay({
    required this.date,
    required this.completedWorkouts,
    required this.workoutMinutes,
    required this.caloriesKcal,
    required this.waterMl,
    required this.sleepMinutes,
  });

  final String date;
  final int completedWorkouts;
  final int workoutMinutes;
  final double? caloriesKcal;
  final int? waterMl;
  final int? sleepMinutes;
}

class DashboardWorkoutSummary {
  const DashboardWorkoutSummary({
    required this.scheduledCount,
    required this.completedCount,
    required this.totalDurationMinutes,
    required this.upcomingPlanName,
  });

  final int scheduledCount;
  final int completedCount;
  final int totalDurationMinutes;
  final String? upcomingPlanName;
}

class DashboardNutritionSummary {
  const DashboardNutritionSummary({
    required this.mealCount,
    required this.caloriesKcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.fibreG,
    required this.calorieTarget,
  });

  final int mealCount;
  final double caloriesKcal;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double? fibreG;
  final double? calorieTarget;

  double? get remainingCalories =>
      calorieTarget == null ? null : (calorieTarget! - caloriesKcal);
}

class DashboardWeightSummary {
  const DashboardWeightSummary({
    required this.latestRecord,
    required this.hasRecordOnSelectedDate,
    required this.effectiveHeightCm,
    required this.bmi,
    required this.bmiCategory,
    required this.weightChangeKg,
    required this.targetWeightKg,
  });

  final WeightRecord? latestRecord;
  final bool hasRecordOnSelectedDate;
  final double? effectiveHeightCm;
  final double? bmi;
  final String? bmiCategory;
  final double? weightChangeKg;
  final double? targetWeightKg;
}

/// Pure, reusable aggregation engine for M07.8 Main Dashboard.
abstract final class DashboardSummaryEngine {
  static String greetingForHour(int hour) {
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  static DashboardWorkoutSummary summarizeWorkouts({
    required String date,
    required List<WorkoutPlan> plans,
    required List<WorkoutSession> sessions,
  }) {
    final scheduledToday = plans
        .where((p) => p.scheduledDate == date && p.status == 'scheduled')
        .toList();
    final completedToday = sessions.where((s) {
      if (s.status != 'completed') return false;
      final d = FitPulseDateTime.formatLocalDate(s.completedAt ?? s.startedAt);
      return d == date;
    }).toList();
    final totalMin = completedToday.fold<int>(
      0,
      (sum, s) => sum + (s.durationSeconds / 60).round(),
    );
    final upcoming =
        plans
            .where(
              (p) =>
                  p.status == 'scheduled' &&
                  p.scheduledDate.compareTo(date) >= 0,
            )
            .toList()
          ..sort((a, b) => a.scheduledDate.compareTo(b.scheduledDate));

    return DashboardWorkoutSummary(
      scheduledCount: scheduledToday.length,
      completedCount: completedToday.length,
      totalDurationMinutes: totalMin,
      upcomingPlanName: upcoming.isEmpty ? null : upcoming.first.workoutName,
    );
  }

  static DashboardNutritionSummary summarizeNutrition({
    required String date,
    required List<MealRecord> meals,
    double? calorieTarget,
  }) {
    final dayMeals = meals.where((m) => m.mealDate == date).toList();
    if (dayMeals.isEmpty) {
      return DashboardNutritionSummary(
        mealCount: 0,
        caloriesKcal: 0,
        proteinG: 0,
        carbsG: 0,
        fatG: 0,
        fibreG: null,
        calorieTarget: calorieTarget,
      );
    }
    var cal = 0.0;
    var prot = 0.0;
    var carb = 0.0;
    var fat = 0.0;
    var fibreSum = 0.0;
    var hasFibre = false;
    for (final m in dayMeals) {
      cal += m.totalCalories;
      prot += m.totalProtein;
      carb += m.totalCarbohydrates;
      fat += m.totalFat;
      if (m.totalFibre != null) {
        fibreSum += m.totalFibre!;
        hasFibre = true;
      }
    }
    return DashboardNutritionSummary(
      mealCount: dayMeals.length,
      caloriesKcal: cal,
      proteinG: prot,
      carbsG: carb,
      fatG: fat,
      fibreG: hasFibre ? fibreSum : null,
      calorieTarget: calorieTarget,
    );
  }

  static DashboardWeightSummary summarizeWeight({
    required String date,
    required List<WeightRecord> weights,
    double? profileHeightCm,
    double? targetWeightKg,
  }) {
    // Exclude future records when viewing historical dates.
    final eligible =
        weights.where((w) => w.recordDate.compareTo(date) <= 0).toList()
          ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
    if (eligible.isEmpty) {
      return DashboardWeightSummary(
        latestRecord: null,
        hasRecordOnSelectedDate: false,
        effectiveHeightCm: profileHeightCm,
        bmi: null,
        bmiCategory: null,
        weightChangeKg: null,
        targetWeightKg: targetWeightKg,
      );
    }
    final latest = eligible.first;
    final height = latest.heightCmSnapshot ?? profileHeightCm;
    final bmiRes = BmiCalculator.calculate(
      weightKg: latest.weightKg,
      heightCm: height,
    );
    final bmi = bmiRes?.bmi;
    final cat = bmiRes?.classification.label;
    final change = eligible.length >= 2
        ? (latest.weightKg - eligible[1].weightKg)
        : null;
    return DashboardWeightSummary(
      latestRecord: latest,
      hasRecordOnSelectedDate: latest.recordDate == date,
      effectiveHeightCm: height,
      bmi: bmi,
      bmiCategory: cat,
      weightChangeKg: change,
      targetWeightKg: targetWeightKg,
    );
  }

  static List<DashboardWeeklyDay> buildWeeklyOverview({
    required String endDate,
    required List<WorkoutSession> workouts,
    required List<MealRecord> meals,
    required List<WaterRecord> waters,
    required List<SleepRecord> sleeps,
  }) {
    final end = FitPulseDateTime.tryParseLocalDate(endDate) ?? DateTime.now();
    final days = <DashboardWeeklyDay>[];
    for (var i = 6; i >= 0; i--) {
      final d = FitPulseDateTime.formatLocalDate(
        end.subtract(Duration(days: i)),
      );
      final dayWorkouts = workouts.where((w) {
        if (w.status != 'completed') return false;
        return FitPulseDateTime.formatLocalDate(w.completedAt ?? w.startedAt) ==
            d;
      }).toList();
      final dayMeals = meals.where((m) => m.mealDate == d).toList();
      final dayWaters = waters.where((w) => w.recordDate == d).toList();
      final daySleeps = sleeps.where((s) => s.sleepDate == d).toList();

      days.add(
        DashboardWeeklyDay(
          date: d,
          completedWorkouts: dayWorkouts.length,
          workoutMinutes: dayWorkouts.fold<int>(
            0,
            (s, w) => s + (w.durationSeconds / 60).round(),
          ),
          caloriesKcal: dayMeals.isEmpty
              ? null
              : dayMeals.fold<double>(0.0, (s, m) => s + m.totalCalories),
          waterMl: dayWaters.isEmpty
              ? null
              : dayWaters.fold<int>(0, (s, w) => s + w.quantityMl),
          sleepMinutes: daySleeps.isEmpty
              ? null
              : SleepCalculator.calculateNonOverlappingMinutes(daySleeps),
        ),
      );
    }
    return days;
  }

  static List<DashboardRecentActivityItem> buildRecentActivity({
    required String upToDate,
    required List<WorkoutSession> workouts,
    required List<MealRecord> meals,
    required List<WaterRecord> waters,
    required List<SleepRecord> sleeps,
    required List<WeightRecord> weights,
    int limit = 8,
  }) {
    final items = <DashboardRecentActivityItem>[];
    for (final w in workouts) {
      if (w.status != 'completed') continue;
      final ts = w.completedAt ?? w.startedAt;
      final d = FitPulseDateTime.formatLocalDate(ts);
      if (d.compareTo(upToDate) > 0) continue;
      items.add(
        DashboardRecentActivityItem(
          type: DashboardActivityType.workout,
          title: w.workoutName,
          valueLabel: '${(w.durationSeconds / 60).round()} min',
          timestamp: ts,
          date: d,
        ),
      );
    }
    for (final m in meals) {
      if (m.mealDate.compareTo(upToDate) > 0) continue;
      items.add(
        DashboardRecentActivityItem(
          type: DashboardActivityType.meal,
          title: '${m.mealCategory.toUpperCase()} meal',
          valueLabel: '${m.totalCalories.toStringAsFixed(0)} kcal',
          timestamp: m.recordedAt,
          date: m.mealDate,
        ),
      );
    }
    for (final w in waters) {
      if (w.recordDate.compareTo(upToDate) > 0) continue;
      items.add(
        DashboardRecentActivityItem(
          type: DashboardActivityType.water,
          title: 'Water intake',
          valueLabel: '${w.quantityMl} ml',
          timestamp: w.recordedAt,
          date: w.recordDate,
        ),
      );
    }
    for (final s in sleeps) {
      if (s.sleepDate.compareTo(upToDate) > 0) continue;
      items.add(
        DashboardRecentActivityItem(
          type: DashboardActivityType.sleep,
          title: 'Sleep session',
          valueLabel: SleepCalculator.formatDuration(s.sleepDurationMinutes),
          timestamp: s.wakeUpTime,
          date: s.sleepDate,
        ),
      );
    }
    for (final wt in weights) {
      if (wt.recordDate.compareTo(upToDate) > 0) continue;
      items.add(
        DashboardRecentActivityItem(
          type: DashboardActivityType.weight,
          title: 'Weight check-in',
          valueLabel: '${wt.weightKg.toStringAsFixed(1)} kg',
          timestamp: wt.recordedAt,
          date: wt.recordDate,
        ),
      );
    }
    items.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return items.take(limit).toList();
  }
}

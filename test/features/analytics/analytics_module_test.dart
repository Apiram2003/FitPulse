import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:fitpulse/core/theme/app_theme.dart';
import 'package:fitpulse/features/analytics/models/analytics_models.dart';
import 'package:fitpulse/features/analytics/views/analytics_screen.dart';
import 'package:fitpulse/features/goals/models/fitness_goal.dart';
import 'package:fitpulse/features/goals/repositories/goals_repository.dart';
import 'package:fitpulse/features/goals/viewmodels/goals_viewmodel.dart';
import 'package:fitpulse/features/health/models/sleep_record.dart';
import 'package:fitpulse/features/health/models/water_record.dart';
import 'package:fitpulse/features/health/models/weight_record.dart';
import 'package:fitpulse/features/health/repositories/sleep_repository.dart';
import 'package:fitpulse/features/health/repositories/water_repository.dart';
import 'package:fitpulse/features/health/repositories/weight_repository.dart';
import 'package:fitpulse/features/health/viewmodels/sleep_viewmodel.dart';
import 'package:fitpulse/features/health/viewmodels/water_viewmodel.dart';
import 'package:fitpulse/features/health/viewmodels/weight_viewmodel.dart';
import 'package:fitpulse/features/nutrition/models/custom_food.dart';
import 'package:fitpulse/features/nutrition/models/favourite_food.dart';
import 'package:fitpulse/features/nutrition/models/food_item.dart';
import 'package:fitpulse/features/nutrition/models/meal_plan.dart';
import 'package:fitpulse/features/nutrition/models/meal_record.dart';
import 'package:fitpulse/features/nutrition/repositories/food_library_repository.dart';
import 'package:fitpulse/features/nutrition/repositories/nutrition_repository.dart';
import 'package:fitpulse/features/nutrition/viewmodels/nutrition_viewmodel.dart';
import 'package:fitpulse/features/workout/models/custom_exercise.dart';
import 'package:fitpulse/features/workout/models/exercise_item.dart';
import 'package:fitpulse/features/workout/models/workout_plan.dart';
import 'package:fitpulse/features/workout/models/workout_session.dart';
import 'package:fitpulse/features/workout/repositories/exercise_library_repository.dart';
import 'package:fitpulse/features/workout/repositories/workout_repository.dart';
import 'package:fitpulse/features/workout/viewmodels/workout_viewmodel.dart';

class _StubWorkoutRepo implements WorkoutRepository {
  @override
  Stream<List<CustomExercise>> watchCustomExercises(String uid) =>
      Stream.value(const []);
  @override
  Future<void> createCustomExercise(String uid, CustomExercise e) async {}
  @override
  Future<void> updateCustomExercise(String uid, CustomExercise e) async {}
  @override
  Future<void> deleteCustomExercise(String uid, String id) async {}
  @override
  Stream<List<WorkoutPlan>> watchWorkoutPlans(String uid) =>
      Stream.value(const []);
  @override
  Future<void> createWorkoutPlan(String uid, WorkoutPlan p) async {}
  @override
  Future<void> updateWorkoutPlan(String uid, WorkoutPlan p) async {}
  @override
  Future<void> deleteWorkoutPlan(String uid, String id) async {}
  @override
  Stream<List<WorkoutSession>> watchWorkoutSessions(String uid) =>
      Stream.value(const []);
  @override
  Future<void> createWorkoutSession(String uid, WorkoutSession s) async {}
  @override
  Future<void> updateWorkoutSession(String uid, WorkoutSession s) async {}
  @override
  Future<void> deleteWorkoutSession(String uid, String id) async {}
  @override
  Future<void> finishPlannedWorkout({
    required String uid,
    required String planId,
    required String planStatus,
    required WorkoutSession session,
  }) async {}
}

class _StubExLibRepo implements ExerciseLibraryRepository {
  @override
  Future<List<ExerciseItem>> getExercises() async => const [];
  @override
  Future<List<WorkoutTemplate>> getWorkoutTemplates() async => const [];
  @override
  Future<List<ExerciseItem>> searchExercises({
    String query = '',
    String? muscleGroup,
    String? trackingType,
    String? difficulty,
  }) async => const [];
}

class _StubNutritionRepo implements NutritionRepository {
  @override
  Stream<List<CustomFood>> watchCustomFoods(String uid) =>
      Stream.value(const []);
  @override
  Future<void> createCustomFood(String uid, CustomFood f) async {}
  @override
  Future<void> updateCustomFood(String uid, CustomFood f) async {}
  @override
  Future<void> deleteCustomFood(String uid, String id) async {}
  @override
  Stream<List<MealRecord>> watchMealRecords(String uid) =>
      Stream.value(const []);
  @override
  Future<void> createMealRecord(String uid, MealRecord m) async {}
  @override
  Future<void> updateMealRecord(String uid, MealRecord m) async {}
  @override
  Future<void> deleteMealRecord(String uid, String id) async {}
  @override
  Stream<List<MealPlan>> watchMealPlans(String uid) => Stream.value(const []);
  @override
  Future<void> createMealPlan(String uid, MealPlan p) async {}
  @override
  Future<void> updateMealPlan(String uid, MealPlan p) async {}
  @override
  Future<void> deleteMealPlan(String uid, String id) async {}
  @override
  Future<void> consumeMealPlan({
    required String uid,
    required String planId,
    required MealRecord meal,
  }) async {}
  @override
  Stream<List<FavouriteFood>> watchFavourites(String uid) =>
      Stream.value(const []);
  @override
  Future<void> addFavourite(String uid, FavouriteFood f) async {}
  @override
  Future<void> removeFavourite(String uid, String id) async {}
}

class _StubFoodLibRepo implements FoodLibraryRepository {
  @override
  Future<List<FoodItem>> getFoods() async => const [];
  @override
  Future<List<FoodItem>> searchFoods({
    String query = '',
    String? category,
    String? origin,
  }) async => const [];
}

class _StubWaterRepo implements WaterRepository {
  @override
  Stream<List<WaterRecord>> watchWaterRecords(String uid) =>
      Stream.value(const []);
  @override
  Future<void> createWaterRecord(String uid, WaterRecord r) async {}
  @override
  Future<void> updateWaterRecord(String uid, WaterRecord r) async {}
  @override
  Future<void> deleteWaterRecord(String uid, String id) async {}
  @override
  Stream<int?> watchDailyWaterTargetMl(String uid) => Stream.value(null);
  @override
  Future<void> saveDailyWaterTargetMl(String uid, int t) async {}
}

class _StubSleepRepo implements SleepRepository {
  @override
  Stream<List<SleepRecord>> watchSleepRecords(String uid) =>
      Stream.value(const []);
  @override
  Future<void> createSleepRecord(String uid, SleepRecord r) async {}
  @override
  Future<void> updateSleepRecord(String uid, SleepRecord r) async {}
  @override
  Future<void> deleteSleepRecord(String uid, String id) async {}
  @override
  Stream<int?> watchDailySleepTargetMinutes(String uid) => Stream.value(null);
  @override
  Future<void> saveDailySleepTargetMinutes(String uid, int t) async {}
}

class _StubWeightRepo implements WeightRepository {
  @override
  Stream<List<WeightRecord>> watchWeightRecords(String uid) =>
      Stream.value(const []);
  @override
  Future<void> createWeightRecord(String uid, WeightRecord r) async {}
  @override
  Future<void> updateWeightRecord(String uid, WeightRecord r) async {}
  @override
  Future<void> deleteWeightRecord(String uid, String id) async {}
}

class _StubGoalsRepo implements GoalsRepository {
  @override
  Stream<List<FitnessGoal>> watchGoals(String uid) => Stream.value(const []);
  @override
  Future<void> createGoal(String uid, FitnessGoal g) async {}
  @override
  Future<void> updateGoal(String uid, FitnessGoal g) async {}
  @override
  Future<void> deleteGoal(String uid, String id) async {}
  @override
  Stream<List<GoalHistoryEntry>> watchGoalHistory(String uid) =>
      Stream.value(const []);
  @override
  Future<void> upsertGoalHistory(String uid, GoalHistoryEntry e) async {}
}

void main() {
  group('AnalyticsDateRange & AnalyticsEngine', () {
    test('validates custom ranges and builds previous comparable range', () {
      final now = DateTime(2026, 12, 18);
      expect(
        AnalyticsDateRange.validateCustomRange(
          start: DateTime(2026, 12, 18),
          end: DateTime(2026, 12, 10),
          now: now,
        ),
        isNotNull,
      );
      expect(
        AnalyticsDateRange.validateCustomRange(
          start: DateTime(2026, 12, 10),
          end: DateTime(2026, 12, 20),
          now: now,
        ),
        isNotNull,
      );
      expect(
        AnalyticsDateRange.validateCustomRange(
          start: DateTime(2025, 1, 1),
          end: DateTime(2026, 12, 18),
          now: now,
        ),
        isNotNull,
      );

      final r7 = AnalyticsDateRange.fromPeriod(AnalyticsPeriod.days7, now: now);
      expect(r7.startDate, '2026-12-12');
      expect(r7.endDate, '2026-12-18');
      final prev = r7.previousComparableRange();
      expect(prev.startDate, '2026-12-05');
      expect(prev.endDate, '2026-12-11');
    });

    test('computes workout strength volume, nutrition 4/4/9, sleep, weight & report', () {
      final now = DateTime(2026, 12, 18);
      final r7 = AnalyticsDateRange.fromPeriod(AnalyticsPeriod.days7, now: now);

      final sessions = [
        WorkoutSession(
          sessionId: 'ws1',
          workoutName: 'Push',
          startedAt: DateTime(2026, 12, 18, 8, 0),
          completedAt: DateTime(2026, 12, 18, 8, 45),
          durationSeconds: 2700,
          totalExercises: 1,
          completedExercises: 1,
          status: 'completed',
          exerciseRecords: const [
            WorkoutExerciseRecord(
              exerciseId: 'ex_bench',
              name: 'Bench Press',
              trackingType: 'strength',
              setRecords: [
                WorkoutSetRecord(
                  setNumber: 1,
                  reps: 10,
                  weightKg: 60,
                  completed: true,
                ),
                WorkoutSetRecord(
                  setNumber: 2,
                  reps: 8,
                  weightKg: 70,
                  completed: true,
                ),
              ],
            ),
          ],
        ),
        WorkoutSession(
          sessionId: 'ws2',
          workoutName: 'Partial',
          startedAt: DateTime(2026, 12, 17, 8, 0),
          durationSeconds: 900,
          totalExercises: 2,
          completedExercises: 1,
          status: 'partially_completed',
          exerciseRecords: const [],
        ),
      ];

      final meals = [
        MealRecord(
          mealId: 'm1',
          mealCategory: 'lunch',
          mealDate: '2026-12-18',
          recordedAt: DateTime(2026, 12, 18, 12, 30),
          foodItems: const [],
          totalCalories: 1000,
          totalProtein: 50,
          totalCarbohydrates: 100,
          totalFat: 30,
          totalFibre: null,
        ),
      ];

      final weights = [
        WeightRecord(
          recordId: 'w1',
          weightKg: 72.0,
          heightCmSnapshot: 175.0,
          recordedAt: DateTime(2026, 12, 12, 8, 0),
          recordDate: '2026-12-12',
        ),
        WeightRecord(
          recordId: 'w2',
          weightKg: 71.0,
          heightCmSnapshot: 175.0,
          recordedAt: DateTime(2026, 12, 18, 8, 0),
          recordDate: '2026-12-18',
        ),
      ];

      final report = AnalyticsEngine.buildReportData(
        range: r7,
        accountLabel: 'Test User',
        isGuest: false,
        isCachedIncomplete: false,
        sessions: sessions,
        meals: meals,
        weights: weights,
        waters: [
          WaterRecord(
            recordId: 'wa1',
            quantityMl: 2000,
            recordedAt: DateTime(2026, 12, 18, 14, 0),
            recordDate: '2026-12-18',
          ),
        ],
        sleeps: [
          SleepRecord(
            recordId: 'sl1',
            bedtime: DateTime(2026, 12, 17, 22, 30),
            wakeUpTime: DateTime(2026, 12, 18, 6, 30),
            sleepDate: '2026-12-18',
            awakeDurationMinutes: 0,
            sleepDurationMinutes: 480,
            sleepQuality: 5,
          ),
        ],
        goals: const [],
        history: const [],
      );

      expect(report.workout.completedCount, 1);
      expect(report.workout.partiallyCompletedCount, 1);
      expect(report.workout.strengthVolumeKg, 1160); // 10*60 + 8*70
      expect(report.workout.personalBestWeightKg, 70);
      expect(report.nutrition.loggedDayCount, 1);
      expect(report.nutrition.averageDailyCalories, 1000);
      expect(report.nutrition.totalFibreG, isNull);
      expect(report.nutrition.macroEnergyKcal, 50 * 4 + 100 * 4 + 30 * 9);
      expect(report.weight.weightChangeKg, closeTo(-1.0, 0.01));
      expect(report.water.achievedSnapshotDays, isNull);
      expect(report.sleep.averageDailyMinutes, 480);
    });
  });

  group('AnalyticsScreen UI & Accessibility', () {
    testWidgets('renders Guest Analytics at 320x640 2.0x Dark without overflow', (
      tester,
    ) async {
      final workoutVm = WorkoutViewModel(
        workoutRepository: _StubWorkoutRepo(),
        libraryRepository: _StubExLibRepo(),
      );
      final nutritionVm = NutritionViewModel(
        nutritionRepository: _StubNutritionRepo(),
        libraryRepository: _StubFoodLibRepo(),
      );
      final waterVm = WaterViewModel(waterRepository: _StubWaterRepo());
      final sleepVm = SleepViewModel(sleepRepository: _StubSleepRepo());
      final weightVm = WeightViewModel(weightRepository: _StubWeightRepo());
      final goalsVm = GoalsViewModel(goalsRepository: _StubGoalsRepo());
      await goalsVm.bindSession(isGuest: true, uid: null);

      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: workoutVm),
            ChangeNotifierProvider.value(value: nutritionVm),
            ChangeNotifierProvider.value(value: waterVm),
            ChangeNotifierProvider.value(value: sleepVm),
            ChangeNotifierProvider.value(value: weightVm),
            ChangeNotifierProvider.value(value: goalsVm),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
              child: const AnalyticsScreen(isGuestOverride: true),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Analytics'), findsOneWidget);
      expect(find.text('Analytics Overview'), findsOneWidget);
      expect(tester.takeException(), isNull);

      workoutVm.dispose();
      nutritionVm.dispose();
      waterVm.dispose();
      sleepVm.dispose();
      weightVm.dispose();
      goalsVm.dispose();
    });
  });
}

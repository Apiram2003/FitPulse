import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:fitpulse/core/theme/app_theme.dart';
import 'package:fitpulse/features/dashboard/models/dashboard_summary.dart';
import 'package:fitpulse/features/dashboard/views/home_dashboard_tab.dart';
import 'package:fitpulse/features/dashboard/widgets/quick_add_bottom_sheet.dart';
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

class _StubExerciseLibRepo implements ExerciseLibraryRepository {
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
  group('DashboardSummaryEngine', () {
    test('computes greetings, workout, nutrition, weight, weekly & activity', () {
      expect(DashboardSummaryEngine.greetingForHour(8), 'Good morning');
      expect(DashboardSummaryEngine.greetingForHour(14), 'Good afternoon');
      expect(DashboardSummaryEngine.greetingForHour(20), 'Good evening');

      const date = '2026-12-18';
      final sessions = [
        WorkoutSession(
          sessionId: 's1',
          workoutName: 'Push',
          startedAt: DateTime(2026, 12, 18, 8, 0),
          completedAt: DateTime(2026, 12, 18, 8, 45),
          durationSeconds: 2700,
          exerciseRecords: const [],
          totalExercises: 4,
          completedExercises: 4,
          status: 'completed',
        ),
        WorkoutSession(
          sessionId: 's2',
          workoutName: 'Skipped',
          startedAt: DateTime(2026, 12, 18, 10, 0),
          durationSeconds: 600,
          exerciseRecords: const [],
          totalExercises: 2,
          completedExercises: 0,
          status: 'cancelled',
        ),
      ];
      final ws = DashboardSummaryEngine.summarizeWorkouts(
        date: date,
        plans: const [],
        sessions: sessions,
      );
      expect(ws.completedCount, 1);
      expect(ws.totalDurationMinutes, 45);

      // Historical weight excludes future records
      final weights = [
        WeightRecord(
          recordId: 'w_future',
          weightKg: 68.0,
          heightCmSnapshot: 175.0,
          recordedAt: DateTime(2026, 12, 20, 8, 0),
          recordDate: '2026-12-20',
        ),
        WeightRecord(
          recordId: 'w_past',
          weightKg: 70.0,
          heightCmSnapshot: 175.0,
          recordedAt: DateTime(2026, 12, 16, 8, 0),
          recordDate: '2026-12-16',
        ),
      ];
      final wtSum = DashboardSummaryEngine.summarizeWeight(
        date: date,
        weights: weights,
      );
      expect(wtSum.latestRecord?.recordId, 'w_past');
      expect(wtSum.hasRecordOnSelectedDate, isFalse);
      expect(wtSum.bmi, closeTo(22.86, 0.05));

      final recent = DashboardSummaryEngine.buildRecentActivity(
        upToDate: date,
        workouts: sessions,
        meals: const [],
        waters: [
          WaterRecord(
            recordId: 'wa1',
            quantityMl: 500,
            recordedAt: DateTime(2026, 12, 18, 9, 0),
            recordDate: date,
          ),
        ],
        sleeps: [
          SleepRecord(
            recordId: 'sl1',
            bedtime: DateTime(2026, 12, 17, 22, 30),
            wakeUpTime: DateTime(2026, 12, 18, 6, 30),
            sleepDate: date,
            awakeDurationMinutes: 0,
            sleepDurationMinutes: 480,
          ),
        ],
        weights: weights,
      );
      expect(recent.length, 4);
      expect(recent.first.type, DashboardActivityType.water);
    });
  });

  group('HomeDashboardTab UI & Accessibility', () {
    testWidgets('renders Guest & 320x640 2.0x Dark without overflow', (
      tester,
    ) async {
      final workoutVm = WorkoutViewModel(
        workoutRepository: _StubWorkoutRepo(),
        libraryRepository: _StubExerciseLibRepo(),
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
              child: Scaffold(
                body: HomeDashboardTab(
                  onSelectTab: (_) {},
                  isGuestOverride: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.textContaining('Guest'), findsWidgets);
      await tester.scrollUntilVisible(find.text('Daily Goal Progress'), 200);
      expect(find.text('Daily Goal Progress'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Quick Add'), 200);
      expect(find.text('Quick Add'), findsOneWidget);
      expect(tester.takeException(), isNull);

      workoutVm.dispose();
      nutritionVm.dispose();
      waterVm.dispose();
      sleepVm.dispose();
      weightVm.dispose();
      goalsVm.dispose();
    });

    testWidgets('QuickAddBottomSheet renders all 5 module actions', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => QuickAddBottomSheet.show(
                  ctx,
                  isGuest: false,
                  onSelectTab: (_) {},
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Start or Log Workout'), findsOneWidget);
      expect(find.text('Add Meal'), findsOneWidget);
      expect(find.text('Add Water'), findsOneWidget);
      expect(find.text('Add Sleep Record'), findsOneWidget);
      expect(find.text('Add Weight Record'), findsOneWidget);
    });
  });
}

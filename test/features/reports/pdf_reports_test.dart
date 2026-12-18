import 'dart:convert';

import 'package:fitpulse/core/theme/app_theme.dart';
import 'package:fitpulse/features/analytics/models/analytics_models.dart';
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
import 'package:fitpulse/features/nutrition/models/meal_plan.dart';
import 'package:fitpulse/features/nutrition/models/meal_record.dart';
import 'package:fitpulse/features/nutrition/repositories/food_library_repository.dart';
import 'package:fitpulse/features/nutrition/repositories/nutrition_repository.dart';
import 'package:fitpulse/features/nutrition/viewmodels/nutrition_viewmodel.dart';
import 'package:fitpulse/features/reports/services/pdf_report_generator.dart';
import 'package:fitpulse/features/reports/views/progress_reports_screen.dart';
import 'package:fitpulse/features/settings/models/app_settings.dart';
import 'package:fitpulse/features/settings/repositories/settings_repository.dart';
import 'package:fitpulse/features/settings/viewmodels/settings_viewmodel.dart';
import 'package:fitpulse/features/workout/models/custom_exercise.dart';
import 'package:fitpulse/features/workout/models/workout_plan.dart';
import 'package:fitpulse/features/workout/models/workout_session.dart';
import 'package:fitpulse/features/workout/repositories/exercise_library_repository.dart';
import 'package:fitpulse/features/workout/repositories/workout_repository.dart';
import 'package:fitpulse/features/workout/viewmodels/workout_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubSettingsRepo implements SettingsRepository {
  @override
  Future<AppSettings> loadLocalPreferences() async => const AppSettings();
  @override
  Future<void> saveLocalPreferences(AppSettings settings) async {}
  @override
  Future<void> saveUserSettings(String uid, AppSettings settings) async {}
  @override
  Stream<AppSettings?> watchUserSettings(String uid) => const Stream.empty();
}

class _StubWorkoutRepo implements WorkoutRepository {
  @override
  Future<void> createCustomExercise(String uid, CustomExercise e) async {}
  @override
  Future<void> createWorkoutPlan(String uid, WorkoutPlan p) async {}
  @override
  Future<void> createWorkoutSession(String uid, WorkoutSession s) async {}
  @override
  Future<void> deleteCustomExercise(String uid, String id) async {}
  @override
  Future<void> deleteWorkoutPlan(String uid, String id) async {}
  @override
  Future<void> deleteWorkoutSession(String uid, String id) async {}
  @override
  Future<void> finishPlannedWorkout({
    required String uid,
    required WorkoutSession session,
    required String planId,
    required String planStatus,
  }) async {}
  @override
  Future<void> updateCustomExercise(String uid, CustomExercise e) async {}
  @override
  Future<void> updateWorkoutPlan(String uid, WorkoutPlan p) async {}
  @override
  Future<void> updateWorkoutSession(String uid, WorkoutSession s) async {}
  @override
  Stream<List<CustomExercise>> watchCustomExercises(String uid) =>
      Stream.value(const []);
  @override
  Stream<List<WorkoutPlan>> watchWorkoutPlans(String uid) =>
      Stream.value(const []);
  @override
  Stream<List<WorkoutSession>> watchWorkoutSessions(String uid) =>
      Stream.value(const []);
}

class _StubNutritionRepo implements NutritionRepository {
  @override
  Future<void> addFavourite(String uid, FavouriteFood f) async {}
  @override
  Future<void> createCustomFood(String uid, CustomFood f) async {}
  @override
  Future<void> createMealPlan(String uid, MealPlan p) async {}
  @override
  Future<void> createMealRecord(String uid, MealRecord m) async {}
  @override
  Future<void> deleteCustomFood(String uid, String id) async {}
  @override
  Future<void> deleteMealPlan(String uid, String id) async {}
  @override
  Future<void> deleteMealRecord(String uid, String id) async {}
  @override
  Future<void> consumeMealPlan({
    required String uid,
    required String planId,
    required MealRecord meal,
  }) async {}
  @override
  Future<void> removeFavourite(String uid, String id) async {}
  @override
  Future<void> updateCustomFood(String uid, CustomFood f) async {}
  @override
  Future<void> updateMealPlan(String uid, MealPlan p) async {}
  @override
  Future<void> updateMealRecord(String uid, MealRecord m) async {}
  @override
  Stream<List<CustomFood>> watchCustomFoods(String uid) =>
      Stream.value(const []);
  @override
  Stream<List<FavouriteFood>> watchFavourites(String uid) =>
      Stream.value(const []);
  @override
  Stream<List<MealPlan>> watchMealPlans(String uid) => Stream.value(const []);
  @override
  Stream<List<MealRecord>> watchMealRecords(String uid) =>
      Stream.value(const []);
}

class _StubWeightRepo implements WeightRepository {
  @override
  Future<void> createWeightRecord(String uid, WeightRecord r) async {}
  @override
  Future<void> deleteWeightRecord(String uid, String id) async {}
  @override
  Future<void> updateWeightRecord(String uid, WeightRecord r) async {}
  @override
  Stream<List<WeightRecord>> watchWeightRecords(String uid) =>
      Stream.value(const []);
}

class _StubWaterRepo implements WaterRepository {
  @override
  Future<void> createWaterRecord(String uid, WaterRecord r) async {}
  @override
  Future<void> deleteWaterRecord(String uid, String id) async {}
  @override
  Future<void> saveDailyWaterTargetMl(String uid, int? ml) async {}
  @override
  Future<void> updateWaterRecord(String uid, WaterRecord r) async {}
  @override
  Stream<int?> watchDailyWaterTargetMl(String uid) => Stream.value(null);
  @override
  Stream<List<WaterRecord>> watchWaterRecords(String uid) =>
      Stream.value(const []);
}

class _StubSleepRepo implements SleepRepository {
  @override
  Future<void> createSleepRecord(String uid, SleepRecord r) async {}
  @override
  Future<void> deleteSleepRecord(String uid, String id) async {}
  @override
  Future<void> saveDailySleepTargetMinutes(String uid, int? min) async {}
  @override
  Future<void> updateSleepRecord(String uid, SleepRecord r) async {}
  @override
  Stream<int?> watchDailySleepTargetMinutes(String uid) => Stream.value(null);
  @override
  Stream<List<SleepRecord>> watchSleepRecords(String uid) =>
      Stream.value(const []);
}

class _StubGoalsRepo implements GoalsRepository {
  @override
  Future<void> createGoal(String uid, FitnessGoal g) async {}
  @override
  Future<void> deleteGoal(String uid, String id) async {}
  @override
  Future<void> upsertGoalHistory(String uid, GoalHistoryEntry e) async {}
  @override
  Future<void> updateGoal(String uid, FitnessGoal g) async {}
  @override
  Stream<List<GoalHistoryEntry>> watchGoalHistory(String uid) =>
      Stream.value(const []);
  @override
  Stream<List<FitnessGoal>> watchGoals(String uid) => Stream.value(const []);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('PdfReportGenerator', () {
    test('builds safe filename without email or UID', () {
      const range = AnalyticsDateRange(
        period: AnalyticsPeriod.days7,
        startDate: '2026-12-12',
        endDate: '2026-12-18',
        dayCount: 7,
      );
      final filename = PdfReportGenerator.buildSafeFilename(range);
      expect(filename, 'fitpulse_progress_report_2026-12-12_to_2026-12-18.pdf');
      expect(filename.contains('@'), isFalse);
    });

    test('generates valid multi-page A4 PDF with empty account, long name, and cached warning', () async {
      final range = AnalyticsDateRange.fromPeriod(
        AnalyticsPeriod.days30,
        now: DateTime(2026, 12, 18),
      );
      final history = List.generate(
        14,
        (i) => GoalHistoryEntry(
          historyId: 'h_$i',
          goalId: 'g1',
          recordDate: '2026-12-${(i + 1).toString().padLeft(2, '0')}',
          targetSnapshot: const {
            'metricType': 'water_ml',
            'comparisonType': 'minimum',
            'targetValue': 2000,
            'unit': 'ml',
            'frequency': 'daily',
          },
          actualValue: 2100,
          progressPercentage: 100,
          achievementStatus: GoalAchievementStatus.achieved,
        ),
      );
      final report = AnalyticsEngine.buildReportData(
        range: range,
        accountLabel: 'Very Long Coursework Student Name For Layout Wrapping',
        isGuest: false,
        isCachedIncomplete: true,
        sessions: const [],
        meals: const [],
        weights: const [],
        waters: const [],
        sleeps: const [],
        goals: const [],
        history: history,
      );

      final bytes = await PdfReportGenerator.generate(report);
      expect(bytes.length, greaterThan(1500));
      expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    });
  });

  testWidgets('ProgressReportsScreen renders period selector and generates PDF', (
    tester,
  ) async {
    final settingsVm = SettingsViewModel(
      settingsRepository: _StubSettingsRepo(),
    );
    final workoutVm = WorkoutViewModel(
      workoutRepository: _StubWorkoutRepo(),
      libraryRepository: AssetExerciseLibraryRepository(),
    );
    final nutritionVm = NutritionViewModel(
      nutritionRepository: _StubNutritionRepo(),
      libraryRepository: AssetFoodLibraryRepository(),
    );
    final weightVm = WeightViewModel(weightRepository: _StubWeightRepo());
    final waterVm = WaterViewModel(waterRepository: _StubWaterRepo());
    final sleepVm = SleepViewModel(sleepRepository: _StubSleepRepo());
    final goalsVm = GoalsViewModel(goalsRepository: _StubGoalsRepo());

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settingsVm),
          ChangeNotifierProvider.value(value: workoutVm),
          ChangeNotifierProvider.value(value: nutritionVm),
          ChangeNotifierProvider.value(value: weightVm),
          ChangeNotifierProvider.value(value: waterVm),
          ChangeNotifierProvider.value(value: sleepVm),
          ChangeNotifierProvider.value(value: goalsVm),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ProgressReportsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Progress Reports'), findsOneWidget);
    expect(find.text('7D'), findsOneWidget);
    expect(find.text('30D'), findsOneWidget);
    expect(find.text('90D'), findsOneWidget);
    expect(find.text('Generate PDF'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Generate PDF'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pump();
    expect(find.textContaining('PDF generated successfully'), findsOneWidget);
    expect(find.text('PDF Preview'), findsOneWidget);
  });
}

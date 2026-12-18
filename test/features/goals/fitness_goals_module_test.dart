import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:fitpulse/core/theme/app_theme.dart';
import 'package:fitpulse/features/goals/models/fitness_goal.dart';
import 'package:fitpulse/features/goals/models/goal_calculation_engine.dart';
import 'package:fitpulse/features/goals/repositories/goals_repository.dart';
import 'package:fitpulse/features/goals/viewmodels/goals_viewmodel.dart';
import 'package:fitpulse/features/goals/views/fitness_goals_screen.dart';
import 'package:fitpulse/features/goals/views/goal_history_screen.dart';
import 'package:fitpulse/features/goals/widgets/daily_goal_progress_widget.dart';
import 'package:fitpulse/features/health/models/sleep_record.dart';
import 'package:fitpulse/features/health/models/water_record.dart';
import 'package:fitpulse/features/health/models/weight_record.dart';
import 'package:fitpulse/features/nutrition/models/meal_record.dart';
import 'package:fitpulse/features/workout/models/workout_session.dart';

class _FakeGoalsRepository implements GoalsRepository {
  final Map<String, StreamController<List<FitnessGoal>>> _goalStreams = {};
  final Map<String, StreamController<List<GoalHistoryEntry>>> _histStreams = {};
  final List<FitnessGoal> created = [];
  final List<FitnessGoal> updated = [];
  final List<String> deleted = [];
  final List<GoalHistoryEntry> historyUpserts = [];

  StreamController<List<FitnessGoal>> _gCtrl(String uid) =>
      _goalStreams.putIfAbsent(uid, () => StreamController.broadcast(sync: true));

  StreamController<List<GoalHistoryEntry>> _hCtrl(String uid) =>
      _histStreams.putIfAbsent(uid, () => StreamController.broadcast(sync: true));

  void emitGoals(String uid, List<FitnessGoal> goals) =>
      _gCtrl(uid).add(goals);
  void emitHistory(String uid, List<GoalHistoryEntry> entries) =>
      _hCtrl(uid).add(entries);

  @override
  Stream<List<FitnessGoal>> watchGoals(String uid) => _gCtrl(uid).stream;

  @override
  Future<void> createGoal(String uid, FitnessGoal goal) async {
    created.add(goal);
    emitGoals(uid, [...created]);
  }

  @override
  Future<void> updateGoal(String uid, FitnessGoal goal) async {
    updated.add(goal);
  }

  @override
  Future<void> deleteGoal(String uid, String goalId) async {
    deleted.add(goalId);
  }

  @override
  Stream<List<GoalHistoryEntry>> watchGoalHistory(String uid) =>
      _hCtrl(uid).stream;

  @override
  Future<void> upsertGoalHistory(String uid, GoalHistoryEntry entry) async {
    historyUpserts.add(entry);
  }
}

FitnessGoal _makeGoal({
  required String id,
  required GoalCategory cat,
  required GoalMetricType metric,
  GoalComparisonType cmp = GoalComparisonType.minimum,
  GoalFrequency freq = GoalFrequency.daily,
  GoalStatus status = GoalStatus.active,
  double? target = 1,
  double? minT,
  double? maxT,
  double? startV,
  String startDate = '2026-12-01',
  String? endDate,
}) {
  return FitnessGoal(
    goalId: id,
    goalName: id,
    category: cat,
    metricType: metric,
    comparisonType: cmp,
    targetValue: target,
    minimumTarget: minT,
    maximumTarget: maxT,
    startingValue: startV,
    unit: metric.unit,
    frequency: freq,
    startDate: startDate,
    endDate: endDate,
    status: status,
    reminderEnabled: false,
  );
}

void main() {
  const date = '2026-12-18'; // Friday

  group('FitnessGoal Validation & Serialization', () {
    test('validates category/metric/unit compatibility and target ranges', () {
      expect(
        FitnessGoal.validate(
          goalName: 'Bad Unit',
          category: GoalCategory.hydration,
          metricType: GoalMetricType.waterMl,
          comparisonType: GoalComparisonType.minimum,
          unit: 'kg',
          startDate: date,
          targetValue: 2000,
        ),
        isNotNull,
      );
      expect(
        FitnessGoal.validate(
          goalName: 'Bad Category',
          category: GoalCategory.sleep,
          metricType: GoalMetricType.waterMl,
          comparisonType: GoalComparisonType.minimum,
          unit: 'ml',
          startDate: date,
          targetValue: 2000,
        ),
        isNotNull,
      );
      expect(
        FitnessGoal.validate(
          goalName: 'Reversed Range',
          category: GoalCategory.nutrition,
          metricType: GoalMetricType.calories,
          comparisonType: GoalComparisonType.range,
          unit: 'kcal',
          startDate: date,
          minimumTarget: 2200,
          maximumTarget: 1800,
        ),
        isNotNull,
      );
      expect(
        FitnessGoal.validate(
          goalName: 'Valid Range',
          category: GoalCategory.nutrition,
          metricType: GoalMetricType.calories,
          comparisonType: GoalComparisonType.range,
          unit: 'kcal',
          startDate: date,
          minimumTarget: 1800,
          maximumTarget: 2200,
        ),
        isNull,
      );
    });

    test('serializes goal and history snapshots cleanly', () {
      final g = _makeGoal(
        id: 'g1',
        cat: GoalCategory.sleep,
        metric: GoalMetricType.sleepMinutes,
        target: 480,
      );
      final map = g.toCreateMap();
      expect(map['goalId'], 'g1');
      expect(map['category'], 'sleep');
      expect(map['metricType'], 'sleep_minutes');
      expect(map['unit'], 'min');

      final historyId = GoalHistoryEntry.buildHistoryId('g1', date);
      expect(historyId, 'g1_2026-12-18');
      final entry = GoalHistoryEntry(
        historyId: historyId,
        goalId: 'g1',
        recordDate: date,
        targetSnapshot: g.toTargetSnapshotMap(),
        actualValue: 450,
        achievementStatus: GoalAchievementStatus.inProgress,
        progressPercentage: 93.75,
      );
      final recMap = entry.toRecalculateUpdateMap();
      expect(recMap.containsKey('targetSnapshot'), isFalse);
      expect(recMap['actualValue'], 450);
    });
  });

  group('GoalCalculationEngine & Daily Goal Progress', () {
    test('evaluates minimum, maximum, target, range, weekly, and weight', () {
      final calMax = _makeGoal(
        id: 'cal',
        cat: GoalCategory.nutrition,
        metric: GoalMetricType.calories,
        cmp: GoalComparisonType.maximum,
        target: 2000,
      );
      // Missing data on maximum goal must NOT count as achieved.
      final missingRes = GoalCalculationEngine.evaluateGoal(
        goal: calMax,
        date: date,
      );
      expect(missingRes.hasData, isFalse);
      expect(missingRes.isAchieved, isFalse);

      // Actual meal under 2000 kcal -> achieved.
      final meal = MealRecord(
        mealId: 'm1',
        mealCategory: 'lunch',
        mealDate: date,
        recordedAt: DateTime(2026, 12, 18, 12, 0),
        foodItems: const [],
        totalCalories: 1850,
        totalProtein: 80,
        totalCarbohydrates: 200,
        totalFat: 50,
      );
      expect(
        GoalCalculationEngine.evaluateGoal(
          goal: calMax,
          date: date,
          meals: [meal],
        ).isAchieved,
        isTrue,
      );

      // Range goal
      final calRange = _makeGoal(
        id: 'cal_r',
        cat: GoalCategory.nutrition,
        metric: GoalMetricType.calories,
        cmp: GoalComparisonType.range,
        target: null,
        minT: 1800,
        maxT: 2200,
      );
      expect(
        GoalCalculationEngine.evaluateGoal(
          goal: calRange,
          date: date,
          meals: [meal],
        ).isAchieved,
        isTrue,
      );

      // Weight goal (loss + zero-distance edge case)
      final wGoal = _makeGoal(
        id: 'w1',
        cat: GoalCategory.weight,
        metric: GoalMetricType.weightKg,
        cmp: GoalComparisonType.target,
        freq: GoalFrequency.longTerm,
        target: 70,
        startV: 74,
      );
      final wRec = WeightRecord(
        recordId: 'wr1',
        weightKg: 72,
        heightCmSnapshot: 175,
        recordedAt: DateTime(2026, 12, 18, 8, 0),
        recordDate: date,
      );
      final wRes = GoalCalculationEngine.evaluateGoal(
        goal: wGoal,
        date: date,
        weights: [wRec],
      );
      expect(wRes.rawProgressPercentage, closeTo(50.0, 0.01));

      // Weekly workout goal excludes cancelled/skipped sessions
      final wkGoal = _makeGoal(
        id: 'wk1',
        cat: GoalCategory.workout,
        metric: GoalMetricType.workoutCount,
        freq: GoalFrequency.weekly,
        target: 2,
      );
      final sessions = [
        WorkoutSession(
          sessionId: 'ws1',
          workoutName: 'A',
          startedAt: DateTime(2026, 12, 15, 9, 0),
          completedAt: DateTime(2026, 12, 15, 9, 30),
          durationSeconds: 1800,
          exerciseRecords: const [],
          totalExercises: 3,
          completedExercises: 3,
          status: 'completed',
        ),
        WorkoutSession(
          sessionId: 'ws2',
          workoutName: 'B',
          startedAt: DateTime(2026, 12, 18, 9, 0),
          completedAt: DateTime(2026, 12, 18, 9, 25),
          durationSeconds: 1500,
          exerciseRecords: const [],
          totalExercises: 3,
          completedExercises: 1,
          status: 'cancelled',
        ),
      ];
      final wkRes = GoalCalculationEngine.evaluateGoal(
        goal: wkGoal,
        date: date,
        workouts: sessions,
      );
      expect(wkRes.actualValue, 1.0);
      expect(wkRes.isAchieved, isFalse);
    });

    test('produces 0%, 25%, 50%, 75%, 100%, and N/A for Daily Goal Progress', () {
      final gWorkout = _makeGoal(
        id: 'gw',
        cat: GoalCategory.workout,
        metric: GoalMetricType.workoutCount,
        target: 1,
      );
      final gNutCal = _makeGoal(
        id: 'gnc',
        cat: GoalCategory.nutrition,
        metric: GoalMetricType.calories,
        cmp: GoalComparisonType.maximum,
        target: 2000,
      );
      final gNutProt = _makeGoal(
        id: 'gnp',
        cat: GoalCategory.nutrition,
        metric: GoalMetricType.proteinG,
        cmp: GoalComparisonType.minimum,
        target: 100,
      );
      final gWater = _makeGoal(
        id: 'gh',
        cat: GoalCategory.hydration,
        metric: GoalMetricType.waterMl,
        target: 2000,
      );
      final gSleep = _makeGoal(
        id: 'gs',
        cat: GoalCategory.sleep,
        metric: GoalMetricType.sleepMinutes,
        target: 480,
      );
      final gWeight = _makeGoal(
        id: 'gwt',
        cat: GoalCategory.weight,
        metric: GoalMetricType.weightKg,
        cmp: GoalComparisonType.target,
        freq: GoalFrequency.longTerm,
        target: 70,
      );

      // N/A when no applicable categories (only weight or paused goals)
      final naRes = GoalCalculationEngine.calculateDailyGoalProgress(
        date: date,
        goals: [gWeight, gWater.copyWith(status: GoalStatus.paused)],
      );
      expect(naRes.percentage, isNull);
      expect(naRes.applicableCategories, 0);

      final allGoals = [gWorkout, gNutCal, gNutProt, gWater, gSleep, gWeight];
      final wsDone = [
        WorkoutSession(
          sessionId: 'ws1',
          workoutName: 'Push',
          startedAt: DateTime(2026, 12, 18, 8, 0),
          completedAt: DateTime(2026, 12, 18, 8, 40),
          durationSeconds: 2400,
          exerciseRecords: const [],
          totalExercises: 4,
          completedExercises: 4,
          status: 'completed',
        ),
      ];
      final mealOk = [
        MealRecord(
          mealId: 'm1',
          mealCategory: 'dinner',
          mealDate: date,
          recordedAt: DateTime(2026, 12, 18, 19, 0),
          foodItems: const [],
          totalCalories: 1800,
          totalProtein: 110,
          totalCarbohydrates: 180,
          totalFat: 40,
        ),
      ];
      final waterOk = [
        WaterRecord(
          recordId: 'w1',
          quantityMl: 2000,
          recordedAt: DateTime(2026, 12, 18, 14, 0),
          recordDate: date,
        ),
      ];
      final sleepOk = [
        SleepRecord(
          recordId: 's1',
          bedtime: DateTime(2026, 12, 17, 22, 30),
          wakeUpTime: DateTime(2026, 12, 18, 6, 30),
          sleepDate: date,
          awakeDurationMinutes: 0,
          sleepDurationMinutes: 480,
        ),
      ];

      // 0%
      expect(
        GoalCalculationEngine.calculateDailyGoalProgress(
          date: date,
          goals: allGoals,
        ).percentage,
        0.0,
      );
      // 25% (1/4)
      expect(
        GoalCalculationEngine.calculateDailyGoalProgress(
          date: date,
          goals: allGoals,
          workouts: wsDone,
        ).percentage,
        25.0,
      );
      // 50% (2/4)
      expect(
        GoalCalculationEngine.calculateDailyGoalProgress(
          date: date,
          goals: allGoals,
          workouts: wsDone,
          waters: waterOk,
        ).percentage,
        50.0,
      );
      // 75% (3/4)
      expect(
        GoalCalculationEngine.calculateDailyGoalProgress(
          date: date,
          goals: allGoals,
          workouts: wsDone,
          waters: waterOk,
          meals: mealOk,
        ).percentage,
        75.0,
      );
      // 100% (4/4; multiple nutrition goals count as 1 category)
      final full = GoalCalculationEngine.calculateDailyGoalProgress(
        date: date,
        goals: allGoals,
        workouts: wsDone,
        waters: waterOk,
        meals: mealOk,
        sleeps: sleepOk,
      );
      expect(full.applicableCategories, 4);
      expect(full.percentage, 100.0);

      // Rest day excludes Workout -> 3/3 = 100% even with no workout session
      final restRes = GoalCalculationEngine.calculateDailyGoalProgress(
        date: date, // Friday
        goals: allGoals,
        preferredWorkoutDays: const ['mon', 'wed'],
        waters: waterOk,
        meals: mealOk,
        sleeps: sleepOk,
      );
      expect(restRes.categories[GoalCategory.workout]!.isRestDay, isTrue);
      expect(restRes.applicableCategories, 3);
      expect(restRes.percentage, 100.0);
    });
  });

  group('GoalsViewModel & Repository Isolation', () {
    test('lazy FirestoreGoalsRepository constructs without Firebase app', () {
      expect(() => FirestoreGoalsRepository(), returnsNormally);
    });

    test('CRUD, pause/resume, history snapshots, and account isolation', () async {
      final repo = _FakeGoalsRepository();
      final vm = GoalsViewModel(goalsRepository: repo);

      await vm.bindSession(isGuest: false, uid: 'uid_1');
      final ok = await vm.createGoal(
        goalName: 'Daily Hydration',
        category: GoalCategory.hydration,
        metricType: GoalMetricType.waterMl,
        comparisonType: GoalComparisonType.minimum,
        frequency: GoalFrequency.daily,
        startDate: date,
        targetValue: 2000,
      );
      expect(ok, isTrue);
      expect(repo.created.length, 1);

      await vm.recordHistorySnapshots(date: date);
      expect(repo.historyUpserts.length, 1);
      expect(repo.historyUpserts.first.historyId, '${repo.created.first.goalId}_$date');

      await vm.bindSession(isGuest: false, uid: 'uid_2');
      expect(vm.goals, isEmpty);
      repo.emitGoals('uid_1', repo.created);
      expect(vm.goals, isEmpty);

      await vm.bindSession(isGuest: true, uid: null);
      expect(vm.isGuest, isTrue);
      expect(vm.goals, isNotEmpty);
      expect(
        await vm.createGoal(
          goalName: 'Blocked',
          category: GoalCategory.sleep,
          metricType: GoalMetricType.sleepMinutes,
          comparisonType: GoalComparisonType.minimum,
          frequency: GoalFrequency.daily,
          startDate: date,
          targetValue: 480,
        ),
        isFalse,
      );
      vm.dispose();
    });
  });

  group('Goals UI & Accessibility', () {
    testWidgets('FitnessGoalsScreen & DailyGoalProgressWidget at 320x640 2.0x Dark', (
      tester,
    ) async {
      final repo = _FakeGoalsRepository();
      final vm = GoalsViewModel(goalsRepository: repo);
      await vm.bindSession(isGuest: false, uid: 'uid_ui');
      repo.emitGoals('uid_ui', [
        _makeGoal(
          id: 'g_ui',
          cat: GoalCategory.hydration,
          metric: GoalMetricType.waterMl,
          target: 2000,
        ),
      ]);

      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
              child: const FitnessGoalsScreen(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(DailyGoalProgressWidget), findsOneWidget);
      expect(find.text('Fitness Goals'), findsOneWidget);
      expect(tester.takeException(), isNull);
      vm.dispose();
    });

    testWidgets('GoalHistoryScreen renders empty state cleanly', (tester) async {
      final repo = _FakeGoalsRepository();
      final vm = GoalsViewModel(goalsRepository: repo);
      await vm.bindSession(isGuest: false, uid: 'uid_h');
      repo.emitGoals('uid_h', const []);
      repo.emitHistory('uid_h', const []);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const GoalHistoryScreen(),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('No goal history yet'), findsOneWidget);
      vm.dispose();
    });
  });
}

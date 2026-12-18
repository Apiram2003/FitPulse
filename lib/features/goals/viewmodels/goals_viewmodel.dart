import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/data/firestore_helpers.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../health/models/sleep_record.dart';
import '../../health/models/water_record.dart';
import '../../health/models/weight_record.dart';
import '../../nutrition/models/meal_record.dart';
import '../../workout/models/workout_session.dart';
import '../models/fitness_goal.dart';
import '../models/goal_calculation_engine.dart';
import '../repositories/goals_repository.dart';

class GoalsGuestDemoData {
  const GoalsGuestDemoData({
    required this.label,
    required this.disclaimer,
    required this.goals,
    required this.workouts,
    required this.meals,
    required this.waters,
    required this.sleeps,
    required this.weights,
  });

  final String label;
  final String disclaimer;
  final List<FitnessGoal> goals;
  final List<WorkoutSession> workouts;
  final List<MealRecord> meals;
  final List<WaterRecord> waters;
  final List<SleepRecord> sleeps;
  final List<WeightRecord> weights;
}

/// Central ViewModel for M07.7 Fitness Goals, Daily Goal Progress, and Goal History.
class GoalsViewModel extends ChangeNotifier {
  GoalsViewModel({required GoalsRepository goalsRepository})
    : _repo = goalsRepository {
    if (_repo is FirestoreGoalsRepository) {
      _repo.onAsyncWriteError = _handleAsyncWriteError;
    }
  }

  final GoalsRepository _repo;
  final SubscriptionBag _subs = SubscriptionBag();

  bool _isGuest = false;
  String? _uid;
  int _sessionEpoch = 0;
  List<String>? _preferredWorkoutDays;

  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;
  String? _syncMessage;
  List<FitnessGoal> _goals = const [];
  List<GoalHistoryEntry> _history = const [];
  GoalsGuestDemoData? _guestDemo;
  String _selectedDate = FitPulseDateTime.formatLocalDate(DateTime.now());
  GoalCategory? _categoryFilter;

  // Cross-module source records injected from existing ViewModels (no duplicate streams).
  List<WorkoutSession> _workouts = const [];
  List<MealRecord> _meals = const [];
  List<WaterRecord> _waters = const [];
  List<SleepRecord> _sleeps = const [];
  List<WeightRecord> _weights = const [];

  bool get isGuest => _isGuest;
  String? get uid => _uid;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;
  String? get syncMessage => _syncMessage;
  String get selectedDate => _selectedDate;
  GoalCategory? get categoryFilter => _categoryFilter;
  GoalsGuestDemoData? get guestDemo => _guestDemo;
  List<String>? get preferredWorkoutDays => _preferredWorkoutDays;

  List<FitnessGoal> get goals =>
      _isGuest ? (_guestDemo?.goals ?? const []) : _goals;

  List<GoalHistoryEntry> get historyEntries => _isGuest ? const [] : _history;

  bool get hasPendingWrites =>
      !_isGuest &&
      (_goals.any((g) => g.hasPendingWrites) ||
          _history.any((h) => h.hasPendingWrites));

  bool get isFromCache =>
      !_isGuest &&
      (_goals.any((g) => g.isFromCache) || _history.any((h) => h.isFromCache));

  List<FitnessGoal> get activeGoals =>
      filteredGoals.where((g) => g.status == GoalStatus.active).toList();
  List<FitnessGoal> get pausedGoals =>
      filteredGoals.where((g) => g.status == GoalStatus.paused).toList();
  List<FitnessGoal> get completedGoals =>
      filteredGoals.where((g) => g.status == GoalStatus.completed).toList();

  List<FitnessGoal> get filteredGoals {
    if (_categoryFilter == null) return goals;
    return goals.where((g) => g.category == _categoryFilter).toList();
  }

  DailyGoalProgressSummary get dailyGoalProgress {
    return GoalCalculationEngine.calculateDailyGoalProgress(
      date: _selectedDate,
      goals: goals,
      preferredWorkoutDays: _isGuest ? null : _preferredWorkoutDays,
      workouts: _isGuest ? (_guestDemo?.workouts ?? const []) : _workouts,
      meals: _isGuest ? (_guestDemo?.meals ?? const []) : _meals,
      waters: _isGuest ? (_guestDemo?.waters ?? const []) : _waters,
      sleeps: _isGuest ? (_guestDemo?.sleeps ?? const []) : _sleeps,
    );
  }

  GoalProgressResult evaluateGoal(FitnessGoal goal, {String? date}) {
    return GoalCalculationEngine.evaluateGoal(
      goal: goal,
      date: date ?? _selectedDate,
      workouts: _isGuest ? (_guestDemo?.workouts ?? const []) : _workouts,
      meals: _isGuest ? (_guestDemo?.meals ?? const []) : _meals,
      waters: _isGuest ? (_guestDemo?.waters ?? const []) : _waters,
      sleeps: _isGuest ? (_guestDemo?.sleeps ?? const []) : _sleeps,
      weights: _isGuest ? (_guestDemo?.weights ?? const []) : _weights,
    );
  }

  /// Exposes active target value for cross-module dashboards (e.g. Nutrition/Weight).
  FitnessGoal? activeGoalForMetric(GoalMetricType metric) {
    for (final g in goals) {
      if (g.metricType == metric && g.status == GoalStatus.active) {
        return g;
      }
    }
    return null;
  }

  void updateModuleRecords({
    List<WorkoutSession>? workouts,
    List<MealRecord>? meals,
    List<WaterRecord>? waters,
    List<SleepRecord>? sleeps,
    List<WeightRecord>? weights,
  }) {
    _workouts = workouts ?? _workouts;
    _meals = meals ?? _meals;
    _waters = waters ?? _waters;
    _sleeps = sleeps ?? _sleeps;
    _weights = weights ?? _weights;
    notifyListeners();
  }

  void setCategoryFilter(GoalCategory? category) {
    if (_categoryFilter == category) return;
    _categoryFilter = category;
    notifyListeners();
  }

  void selectDate(String date) {
    if (_selectedDate == date) return;
    _selectedDate = date;
    notifyListeners();
  }

  void shiftSelectedDate(int deltaDays) {
    final parsed =
        FitPulseDateTime.tryParseLocalDate(_selectedDate) ?? DateTime.now();
    final next = parsed.add(Duration(days: deltaDays));
    final nextStr = FitPulseDateTime.formatLocalDate(next);
    final todayStr = FitPulseDateTime.formatLocalDate(DateTime.now());
    if (nextStr.compareTo(todayStr) > 0) return;
    _selectedDate = nextStr;
    notifyListeners();
  }

  void clearSyncMessage() {
    _syncMessage = null;
    notifyListeners();
  }

  void _handleAsyncWriteError(Object error) {
    _syncMessage = 'Pending write failed to sync: $error';
    notifyListeners();
  }

  Future<void> bindSession({
    required bool isGuest,
    required String? uid,
    List<String>? preferredWorkoutDays,
  }) async {
    final daysChanged = !listEquals(_preferredWorkoutDays, preferredWorkoutDays);
    if (_isGuest == isGuest && _uid == uid) {
      if (daysChanged) {
        _preferredWorkoutDays = preferredWorkoutDays;
        notifyListeners();
      }
      return;
    }
    _sessionEpoch++;
    _subs.clear();
    _isGuest = isGuest;
    _uid = uid;
    _preferredWorkoutDays = preferredWorkoutDays;
    _goals = const [];
    _history = const [];
    _errorMessage = null;
    _syncMessage = null;
    _isLoading = false;
    _isSaving = false;
    if (!isGuest) {
      _guestDemo = null;
    }
    notifyListeners();
    await load();
  }

  Future<void> load() async {
    final epoch = _sessionEpoch;
    final boundUid = _uid;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    if (_isGuest) {
      try {
        await _loadGuestDemo(epoch);
      } catch (e) {
        if (epoch != _sessionEpoch) return;
        _errorMessage = e.toString();
      } finally {
        if (epoch == _sessionEpoch) {
          _isLoading = false;
          notifyListeners();
        }
      }
      return;
    }

    if (boundUid == null || boundUid.isEmpty) {
      _isLoading = false;
      notifyListeners();
      return;
    }

    _subs.clear();
    _subs.add(
      _repo.watchGoals(boundUid).listen(
        (items) {
          if (epoch != _sessionEpoch || _uid != boundUid) return;
          _goals = items;
          _isLoading = false;
          _errorMessage = null;
          notifyListeners();
        },
        onError: (Object e) {
          if (epoch != _sessionEpoch || _uid != boundUid) return;
          _isLoading = false;
          _errorMessage = e.toString();
          notifyListeners();
        },
      ),
    );
    _subs.add(
      _repo.watchGoalHistory(boundUid).listen(
        (items) {
          if (epoch != _sessionEpoch || _uid != boundUid) return;
          _history = items;
          notifyListeners();
        },
        onError: (Object _) {},
      ),
    );
  }

  Future<void> _loadGuestDemo(int epoch) async {
    final today = FitPulseDateTime.formatLocalDate(DateTime.now());
    final now = DateTime.now();
    var label = 'Sample Guest Data (Fictional)';
    var disclaimer =
        'Fictional sample records stored locally for read-only Guest Mode preview.';
    var calTarget = 2100.0;
    var calActual = 1840.0;
    var waterTarget = 2500.0;
    var waterActual = 1750;
    var sleepTarget = 480.0;
    var sleepActual = 450;
    var weightActual = 71.4;

    try {
      final raw = await rootBundle.loadString('assets/data/guest_demo_data.json');
      if (epoch != _sessionEpoch) return;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      label = (json['label'] as String?) ?? label;
      disclaimer = (json['disclaimer'] as String?) ?? disclaimer;
      final s = (json['summary'] as Map<String, dynamic>?) ?? {};
      calTarget = (s['dailyCalorieTargetKcal'] as num?)?.toDouble() ?? calTarget;
      calActual = (s['dailyCaloriesKcal'] as num?)?.toDouble() ?? calActual;
      waterTarget = (s['dailyWaterTargetMl'] as num?)?.toDouble() ?? waterTarget;
      waterActual = (s['dailyWaterMl'] as num?)?.toInt() ?? waterActual;
      sleepTarget = (s['sleepTargetMinutes'] as num?)?.toDouble() ?? sleepTarget;
      sleepActual = (s['lastSleepMinutes'] as num?)?.toInt() ?? sleepActual;
      weightActual = (s['latestWeightKg'] as num?)?.toDouble() ?? weightActual;
    } catch (_) {}

    if (epoch != _sessionEpoch) return;
    _guestDemo = GoalsGuestDemoData(
      label: label,
      disclaimer: disclaimer,
      goals: [
        FitnessGoal(
          goalId: 'guest_workout',
          goalName: 'Daily Workout Session',
          category: GoalCategory.workout,
          metricType: GoalMetricType.workoutCount,
          comparisonType: GoalComparisonType.minimum,
          targetValue: 1,
          unit: 'sessions',
          frequency: GoalFrequency.daily,
          startDate: today,
          status: GoalStatus.active,
          reminderEnabled: false,
        ),
        FitnessGoal(
          goalId: 'guest_nutrition',
          goalName: 'Daily Calorie Target',
          category: GoalCategory.nutrition,
          metricType: GoalMetricType.calories,
          comparisonType: GoalComparisonType.maximum,
          targetValue: calTarget,
          unit: 'kcal',
          frequency: GoalFrequency.daily,
          startDate: today,
          status: GoalStatus.active,
          reminderEnabled: false,
        ),
        FitnessGoal(
          goalId: 'guest_hydration',
          goalName: 'Daily Water Target',
          category: GoalCategory.hydration,
          metricType: GoalMetricType.waterMl,
          comparisonType: GoalComparisonType.minimum,
          targetValue: waterTarget,
          unit: 'ml',
          frequency: GoalFrequency.daily,
          startDate: today,
          status: GoalStatus.active,
          reminderEnabled: false,
        ),
        FitnessGoal(
          goalId: 'guest_sleep',
          goalName: 'Daily Sleep Target',
          category: GoalCategory.sleep,
          metricType: GoalMetricType.sleepMinutes,
          comparisonType: GoalComparisonType.minimum,
          targetValue: sleepTarget,
          unit: 'min',
          frequency: GoalFrequency.daily,
          startDate: today,
          status: GoalStatus.active,
          reminderEnabled: false,
        ),
        FitnessGoal(
          goalId: 'guest_weight',
          goalName: 'Target Weight',
          category: GoalCategory.weight,
          metricType: GoalMetricType.weightKg,
          comparisonType: GoalComparisonType.target,
          startingValue: 74.0,
          targetValue: 69.0,
          unit: 'kg',
          frequency: GoalFrequency.longTerm,
          startDate: today,
          status: GoalStatus.active,
          reminderEnabled: false,
        ),
      ],
      workouts: [
        WorkoutSession(
          sessionId: 'guest_ws_1',
          workoutName: 'Full Body Sample',
          startedAt: now.subtract(const Duration(minutes: 35)),
          completedAt: now,
          durationSeconds: 35 * 60,
          exerciseRecords: const [],
          totalExercises: 4,
          completedExercises: 4,
          status: 'completed',
        ),
      ],
      meals: [
        MealRecord(
          mealId: 'guest_meal_1',
          mealCategory: 'lunch',
          mealDate: today,
          recordedAt: now,
          foodItems: const [],
          totalCalories: calActual,
          totalProtein: 90,
          totalCarbohydrates: 200,
          totalFat: 55,
        ),
      ],
      waters: [
        WaterRecord(
          recordId: 'guest_water_1',
          quantityMl: waterActual,
          recordedAt: now,
          recordDate: today,
        ),
      ],
      sleeps: [
        SleepRecord(
          recordId: 'guest_sleep_1',
          bedtime: now.subtract(Duration(minutes: sleepActual)),
          wakeUpTime: now,
          sleepDate: today,
          awakeDurationMinutes: 0,
          sleepDurationMinutes: sleepActual,
          sleepQuality: 4,
        ),
      ],
      weights: [
        WeightRecord(
          recordId: 'guest_weight_1',
          weightKg: weightActual,
          heightCmSnapshot: 174,
          recordedAt: now,
          recordDate: today,
        ),
      ],
    );
  }

  Future<bool> createGoal({
    required String goalName,
    required GoalCategory category,
    required GoalMetricType metricType,
    required GoalComparisonType comparisonType,
    required GoalFrequency frequency,
    required String startDate,
    String? endDate,
    double? targetValue,
    double? minimumTarget,
    double? maximumTarget,
    double? startingValue,
    bool reminderEnabled = false,
  }) async {
    final boundUid = _uid;
    final epoch = _sessionEpoch;
    if (_isGuest || boundUid == null || _isSaving) return false;

    final validation = FitnessGoal.validate(
      goalName: goalName,
      category: category,
      metricType: metricType,
      comparisonType: comparisonType,
      unit: metricType.unit,
      startDate: startDate,
      endDate: endDate,
      targetValue: targetValue,
      minimumTarget: minimumTarget,
      maximumTarget: maximumTarget,
      startingValue: startingValue,
    );
    if (validation != null) {
      _errorMessage = validation;
      notifyListeners();
      return false;
    }

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final goal = FitnessGoal(
        goalId: FirestoreUserScope.generateStableId('goal'),
        goalName: goalName.trim(),
        category: category,
        metricType: metricType,
        comparisonType: comparisonType,
        targetValue: comparisonType == GoalComparisonType.range
            ? null
            : targetValue,
        minimumTarget: comparisonType == GoalComparisonType.range
            ? minimumTarget
            : null,
        maximumTarget: comparisonType == GoalComparisonType.range
            ? maximumTarget
            : null,
        startingValue: startingValue,
        unit: metricType.unit,
        frequency: frequency,
        startDate: startDate,
        endDate: endDate,
        status: GoalStatus.active,
        reminderEnabled: reminderEnabled,
      );
      await _repo.createGoal(boundUid, goal);
      return true;
    } catch (e) {
      if (epoch == _sessionEpoch) _errorMessage = e.toString();
      return false;
    } finally {
      if (epoch == _sessionEpoch) {
        _isSaving = false;
        notifyListeners();
      }
    }
  }

  Future<bool> updateGoal(FitnessGoal updated) async {
    final boundUid = _uid;
    final epoch = _sessionEpoch;
    if (_isGuest || boundUid == null || _isSaving) return false;

    final validation = FitnessGoal.validate(
      goalName: updated.goalName,
      category: updated.category,
      metricType: updated.metricType,
      comparisonType: updated.comparisonType,
      unit: updated.unit,
      startDate: updated.startDate,
      endDate: updated.endDate,
      targetValue: updated.targetValue,
      minimumTarget: updated.minimumTarget,
      maximumTarget: updated.maximumTarget,
      startingValue: updated.startingValue,
    );
    if (validation != null) {
      _errorMessage = validation;
      notifyListeners();
      return false;
    }

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _repo.updateGoal(boundUid, updated);
      return true;
    } catch (e) {
      if (epoch == _sessionEpoch) _errorMessage = e.toString();
      return false;
    } finally {
      if (epoch == _sessionEpoch) {
        _isSaving = false;
        notifyListeners();
      }
    }
  }

  Future<bool> setGoalStatus(FitnessGoal goal, GoalStatus status) =>
      updateGoal(goal.copyWith(status: status));

  Future<bool> deleteGoal(String goalId) async {
    final boundUid = _uid;
    final epoch = _sessionEpoch;
    if (_isGuest || boundUid == null || _isSaving) return false;

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _repo.deleteGoal(boundUid, goalId);
      return true;
    } catch (e) {
      if (epoch == _sessionEpoch) _errorMessage = e.toString();
      return false;
    } finally {
      if (epoch == _sessionEpoch) {
        _isSaving = false;
        notifyListeners();
      }
    }
  }

  /// Persists or recalculates `goal_history/{goalId}_{date}` snapshots for
  /// active goals without overwriting historical `targetSnapshot`s.
  Future<bool> recordHistorySnapshots({String? date}) async {
    final boundUid = _uid;
    final epoch = _sessionEpoch;
    if (_isGuest || boundUid == null || _isSaving) return false;

    final targetDate = date ?? _selectedDate;
    final active = goals
        .where((g) => GoalCalculationEngine.isGoalEffectiveOnDate(g, targetDate))
        .toList();
    if (active.isEmpty) return false;

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      for (final g in active) {
        final result = evaluateGoal(g, date: targetDate);
        final historyId = GoalHistoryEntry.buildHistoryId(g.goalId, targetDate);
        final entry = GoalHistoryEntry(
          historyId: historyId,
          goalId: g.goalId,
          recordDate: targetDate,
          targetSnapshot: g.toTargetSnapshotMap(),
          actualValue: result.actualValue,
          achievementStatus: result.status,
          progressPercentage: result.rawProgressPercentage,
        );
        await _repo.upsertGoalHistory(boundUid, entry);
      }
      return true;
    } catch (e) {
      if (epoch == _sessionEpoch) _errorMessage = e.toString();
      return false;
    } finally {
      if (epoch == _sessionEpoch) {
        _isSaving = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _subs.clear();
    super.dispose();
  }
}

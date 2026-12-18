import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/routes/app_router.dart';
import 'core/routes/route_guard.dart';
import 'core/services/connectivity_service.dart';
import 'core/services/firebase_initialisation_service.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/viewmodels/auth_session_controller.dart';
import 'features/goals/models/fitness_goal.dart';
import 'features/goals/repositories/goals_repository.dart';
import 'features/goals/viewmodels/goals_viewmodel.dart';
import 'features/health/models/sleep_record.dart';
import 'features/health/models/water_record.dart';
import 'features/health/models/weight_record.dart';
import 'features/health/repositories/sleep_repository.dart';
import 'features/health/repositories/water_repository.dart';
import 'features/health/repositories/weight_repository.dart';
import 'features/health/viewmodels/sleep_viewmodel.dart';
import 'features/health/viewmodels/water_viewmodel.dart';
import 'features/health/viewmodels/weight_viewmodel.dart';
import 'features/nutrition/models/custom_food.dart';
import 'features/nutrition/models/favourite_food.dart';
import 'features/nutrition/models/meal_plan.dart';
import 'features/nutrition/models/meal_record.dart';
import 'features/nutrition/repositories/food_library_repository.dart';
import 'features/nutrition/repositories/nutrition_repository.dart';
import 'features/nutrition/viewmodels/nutrition_viewmodel.dart';
import 'features/notifications/services/notification_service.dart';
import 'features/notifications/viewmodels/notifications_viewmodel.dart';
import 'features/settings/repositories/settings_repository.dart';
import 'features/settings/repositories/theme_preferences_repository.dart';
import 'features/settings/viewmodels/settings_viewmodel.dart';
import 'features/settings/viewmodels/theme_viewmodel.dart';
import 'features/sync/services/sync_coordinator.dart';
import 'features/sync/viewmodels/sync_viewmodel.dart';
import 'features/workout/models/custom_exercise.dart';
import 'features/workout/models/workout_plan.dart';
import 'features/workout/models/workout_session.dart';
import 'features/workout/repositories/exercise_library_repository.dart';
import 'features/workout/repositories/workout_repository.dart';
import 'features/workout/viewmodels/workout_viewmodel.dart';

class FitPulseApp extends StatefulWidget {
  const FitPulseApp({
    super.key,
    this.initializedTheme,
    this.firebase,
    this.authSession,
    this.workoutViewModel,
    this.nutritionViewModel,
    this.weightViewModel,
    this.waterViewModel,
    this.sleepViewModel,
    this.goalsViewModel,
    this.settingsViewModel,
    this.notificationsViewModel,
    this.syncViewModel,
    this.connectivityService,
    this.syncCoordinator,
  });
  final FirebaseInitialisationService? firebase;
  final ThemeViewModel? initializedTheme;
  final AuthSessionController? authSession;
  final WorkoutViewModel? workoutViewModel;
  final NutritionViewModel? nutritionViewModel;
  final WeightViewModel? weightViewModel;
  final WaterViewModel? waterViewModel;
  final SleepViewModel? sleepViewModel;
  final GoalsViewModel? goalsViewModel;
  final SettingsViewModel? settingsViewModel;
  final NotificationsViewModel? notificationsViewModel;
  final SyncViewModel? syncViewModel;
  final ConnectivityService? connectivityService;
  final SyncCoordinator? syncCoordinator;

  @override
  State<FitPulseApp> createState() => _FitPulseAppState();
}

class _FitPulseAppState extends State<FitPulseApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final router = AppRouter(session: widget.authSession);
  late final WorkoutViewModel _workoutVm =
      widget.workoutViewModel ??
      WorkoutViewModel(
        workoutRepository:
            (widget.firebase != null || Firebase.apps.isNotEmpty)
            ? FirestoreWorkoutRepository()
            : _GuestOnlyWorkoutRepository(),
        libraryRepository: AssetExerciseLibraryRepository(),
      );
  late final NutritionViewModel _nutritionVm =
      widget.nutritionViewModel ??
      NutritionViewModel(
        nutritionRepository:
            (widget.firebase != null || Firebase.apps.isNotEmpty)
            ? FirestoreNutritionRepository()
            : _GuestOnlyNutritionRepository(),
        libraryRepository: AssetFoodLibraryRepository(),
      );
  late final WeightViewModel _weightVm =
      widget.weightViewModel ??
      WeightViewModel(
        weightRepository:
            (widget.firebase != null || Firebase.apps.isNotEmpty)
            ? FirestoreWeightRepository()
            : _GuestOnlyWeightRepository(),
      );
  late final WaterViewModel _waterVm =
      widget.waterViewModel ??
      WaterViewModel(
        waterRepository:
            (widget.firebase != null || Firebase.apps.isNotEmpty)
            ? FirestoreWaterRepository()
            : _GuestOnlyWaterRepository(),
      );
  late final SleepViewModel _sleepVm =
      widget.sleepViewModel ??
      SleepViewModel(
        sleepRepository:
            (widget.firebase != null || Firebase.apps.isNotEmpty)
            ? FirestoreSleepRepository()
            : _GuestOnlySleepRepository(),
      );
  late final GoalsViewModel _goalsVm =
      widget.goalsViewModel ??
      GoalsViewModel(
        goalsRepository:
            (widget.firebase != null || Firebase.apps.isNotEmpty)
            ? FirestoreGoalsRepository()
            : _GuestOnlyGoalsRepository(),
      );
  late final SettingsViewModel _settingsVm =
      widget.settingsViewModel ??
      SettingsViewModel(
        settingsRepository: FirestoreSettingsRepository(),
      );
  late final NotificationsViewModel _notificationsVm =
      widget.notificationsViewModel ??
      NotificationsViewModel(service: FlutterLocalNotificationService());
  late final ConnectivityService _connectivityService =
      widget.connectivityService ?? ConnectivityPlusService();
  late final SyncCoordinator _syncCoordinator =
      widget.syncCoordinator ?? FirestoreSyncCoordinator();
  late final SyncViewModel _syncVm =
      widget.syncViewModel ??
      SyncViewModel(
        connectivity: _connectivityService,
        coordinator: _syncCoordinator,
      );
  String? _lastAuthenticatedUid;
  Future<void>? _pendingCacheIsolation;

  @override
  void initState() {
    super.initState();
    widget.authSession?.addListener(_syncWorkoutSession);
    _workoutVm.addListener(_syncGoalsModuleData);
    _nutritionVm.addListener(_syncGoalsModuleData);
    _waterVm.addListener(_syncGoalsModuleData);
    _sleepVm.addListener(_syncGoalsModuleData);
    _weightVm.addListener(_syncGoalsModuleData);
    _settingsVm.addListener(_syncNotificationsDependencies);
    _workoutVm.addListener(_syncNotificationsDependencies);
    _nutritionVm.addListener(_syncNotificationsDependencies);
    _goalsVm.addListener(_syncNotificationsDependencies);
    _weightVm.addListener(_notifySyncChanged);
    _waterVm.addListener(_notifySyncChanged);
    _sleepVm.addListener(_notifySyncChanged);
    _syncVm.attachModules(
      workout: _workoutVm,
      nutrition: _nutritionVm,
      weight: _weightVm,
      water: _waterVm,
      sleep: _sleepVm,
      goals: _goalsVm,
      settings: _settingsVm,
      session: widget.authSession,
    );
    if (widget.connectivityService == null) {
      _connectivityService.initialize();
    }
    if (widget.notificationsViewModel == null) {
      _notificationsVm.initialize(onTap: _handleNotificationTap);
    }
    if (widget.authSession != null ||
        widget.workoutViewModel != null ||
        widget.nutritionViewModel != null ||
        widget.weightViewModel != null ||
        widget.waterViewModel != null ||
        widget.sleepViewModel != null ||
        widget.goalsViewModel != null ||
        widget.settingsViewModel != null) {
      Future.microtask(_syncWorkoutSession);
    }
  }

  void _syncGoalsModuleData() {
    _goalsVm.updateModuleRecords(
      workouts: _workoutVm.sessions,
      meals: _nutritionVm.mealRecords,
      waters: _waterVm.records,
      sleeps: _sleepVm.records,
      weights: _weightVm.records,
    );
  }

  void _syncNotificationsDependencies() {
    _notificationsVm.updateDependencies(
      settings: _settingsVm.settings,
      profile: widget.authSession?.profile,
      workoutPlans: _workoutVm.plans,
      mealPlans: _nutritionVm.mealPlans,
      goals: _goalsVm.goals,
    );
    _syncVm.notifyModuleUpdated();
  }

  void _notifySyncChanged() => _syncVm.notifyModuleUpdated();

  void _handleNotificationTap(String? payload) {
    if (payload == null || payload.isEmpty) return;
    final access = widget.authSession?.accessState ?? AccessState.visitor;
    if (!RouteGuard.allows(payload, access)) return;
    _navigatorKey.currentState?.pushNamed(payload);
  }

  @override
  void dispose() {
    widget.authSession?.removeListener(_syncWorkoutSession);
    _workoutVm.removeListener(_syncGoalsModuleData);
    _nutritionVm.removeListener(_syncGoalsModuleData);
    _waterVm.removeListener(_syncGoalsModuleData);
    _sleepVm.removeListener(_syncGoalsModuleData);
    _weightVm.removeListener(_syncGoalsModuleData);
    _settingsVm.removeListener(_syncNotificationsDependencies);
    _workoutVm.removeListener(_syncNotificationsDependencies);
    _nutritionVm.removeListener(_syncNotificationsDependencies);
    _goalsVm.removeListener(_syncNotificationsDependencies);
    _weightVm.removeListener(_notifySyncChanged);
    _waterVm.removeListener(_notifySyncChanged);
    _sleepVm.removeListener(_notifySyncChanged);
    if (widget.workoutViewModel == null) {
      _workoutVm.dispose();
    }
    if (widget.nutritionViewModel == null) {
      _nutritionVm.dispose();
    }
    if (widget.weightViewModel == null) {
      _weightVm.dispose();
    }
    if (widget.waterViewModel == null) {
      _waterVm.dispose();
    }
    if (widget.sleepViewModel == null) {
      _sleepVm.dispose();
    }
    if (widget.goalsViewModel == null) {
      _goalsVm.dispose();
    }
    if (widget.settingsViewModel == null) {
      _settingsVm.dispose();
    }
    if (widget.notificationsViewModel == null) {
      _notificationsVm.dispose();
    }
    if (widget.syncViewModel == null) {
      _syncVm.dispose();
    }
    if (widget.connectivityService == null) {
      _connectivityService.dispose();
    }
    super.dispose();
  }

  Future<void> _syncWorkoutSession() async {
    final s = widget.authSession;
    final eligible = s?.accessState == AccessState.eligible;
    final guest = s == null || s.accessState == AccessState.guest;
    final uid = eligible ? s?.user?.uid : null;

    if (_lastAuthenticatedUid != null && _lastAuthenticatedUid != uid) {
      // Stop all previous-account listeners and clear in-memory state first.
      await _workoutVm.bindSession(uid: null, isGuest: guest);
      await _nutritionVm.bindSession(uid: null, isGuest: guest);
      await _weightVm.bindSession(uid: null, isGuest: guest);
      await _waterVm.bindSession(uid: null, isGuest: guest);
      await _sleepVm.bindSession(uid: null, isGuest: guest);
      await _goalsVm.bindSession(uid: null, isGuest: guest);
      await _settingsVm.bindSession(uid: null, isGuest: guest);
      await _notificationsVm.bindSession(uid: null, isGuest: guest);
      _syncVm.bindSession(uid: null, isGuest: guest);

      final cacheFuture = _syncCoordinator.clearAccountCacheSafely();
      _pendingCacheIsolation = cacheFuture.then((status) {
        if (status == CacheIsolationStatus.failed) {
          throw StateError('Failed to isolate local account cache safely.');
        }
      });
      await _pendingCacheIsolation;
      _pendingCacheIsolation = null;
    } else if (_pendingCacheIsolation != null) {
      await _pendingCacheIsolation;
    }

    _lastAuthenticatedUid = uid;
    await _workoutVm.bindSession(uid: uid, isGuest: guest);
    await _nutritionVm.bindSession(uid: uid, isGuest: guest);
    await _weightVm.bindSession(
      uid: uid,
      isGuest: guest,
      profileHeightCm: eligible ? s?.profile?.heightCm : null,
    );
    await _waterVm.bindSession(uid: uid, isGuest: guest);
    await _sleepVm.bindSession(uid: uid, isGuest: guest);
    await _goalsVm.bindSession(
      uid: uid,
      isGuest: guest,
      preferredWorkoutDays: eligible ? s?.profile?.preferredWorkoutDays : null,
    );
    await _settingsVm.bindSession(uid: uid, isGuest: guest);
    await _notificationsVm.bindSession(
      uid: uid,
      isGuest: guest,
      settings: _settingsVm.settings,
      profile: eligible ? s?.profile : null,
      workoutPlans: _workoutVm.plans,
      mealPlans: _nutritionVm.mealPlans,
      goals: _goalsVm.goals,
    );
    _syncVm.bindSession(uid: uid, isGuest: guest);
  }

  @override
  Widget build(BuildContext context) {
    final app = ChangeNotifierProvider(
      create: (_) =>
          widget.initializedTheme ??
          ThemeViewModel(ThemePreferencesRepository()),
      child: Consumer<ThemeViewModel>(
        builder: (_, vm, child) => MaterialApp(
          navigatorKey: _navigatorKey,
          builder: widget.firebase == null ? null : _startupStatus,
          title: 'FitPulse',
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: vm.mode,
          themeAnimationDuration: Duration.zero,
          onGenerateRoute: router.generate,
          onGenerateInitialRoutes: (_) => [
            router.generate(
              const RouteSettings(name: Navigator.defaultRouteName),
            ),
          ],
        ),
      ),
    );
    Widget root = ChangeNotifierProvider.value(
      value: _syncVm,
      child: ChangeNotifierProvider.value(
        value: _notificationsVm,
        child: ChangeNotifierProvider.value(
        value: _settingsVm,
        child: ChangeNotifierProvider.value(
          value: _goalsVm,
          child: ChangeNotifierProvider.value(
            value: _sleepVm,
            child: ChangeNotifierProvider.value(
              value: _waterVm,
              child: ChangeNotifierProvider.value(
                value: _weightVm,
                child: ChangeNotifierProvider.value(
                  value: _nutritionVm,
                  child: ChangeNotifierProvider.value(value: _workoutVm, child: app),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
    );
    final firebase = widget.firebase;
    if (firebase != null) {
      root = ChangeNotifierProvider.value(value: firebase, child: root);
    }
    final session = widget.authSession;
    if (session != null) {
      root = ChangeNotifierProvider.value(value: session, child: root);
    }
    return root;
  }

  Widget _startupStatus(BuildContext context, Widget? navigator) {
    final firebase = context.watch<FirebaseInitialisationService>();
    return Column(
      children: [
        if (firebase.status == FirebaseStatus.failed)
          Material(
            color: Theme.of(context).colorScheme.errorContainer,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Cloud services unavailable. Guest Mode still works.',
                      ),
                    ),
                    TextButton(
                      onPressed: firebase.start,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(key: const ValueKey('navigation'), child: navigator!),
      ],
    );
  }
}

class _GuestOnlyWorkoutRepository implements WorkoutRepository {
  @override
  Stream<List<CustomExercise>> watchCustomExercises(String uid) =>
      const Stream.empty();
  @override
  Future<void> createCustomExercise(
    String uid,
    CustomExercise exercise,
  ) async {}
  @override
  Future<void> updateCustomExercise(
    String uid,
    CustomExercise exercise,
  ) async {}
  @override
  Future<void> deleteCustomExercise(String uid, String exerciseId) async {}
  @override
  Stream<List<WorkoutPlan>> watchWorkoutPlans(String uid) =>
      const Stream.empty();
  @override
  Future<void> createWorkoutPlan(String uid, WorkoutPlan plan) async {}
  @override
  Future<void> updateWorkoutPlan(String uid, WorkoutPlan plan) async {}
  @override
  Future<void> deleteWorkoutPlan(String uid, String planId) async {}
  @override
  Stream<List<WorkoutSession>> watchWorkoutSessions(String uid) =>
      const Stream.empty();
  @override
  Future<void> createWorkoutSession(String uid, WorkoutSession session) async {}
  @override
  Future<void> updateWorkoutSession(String uid, WorkoutSession session) async {}
  @override
  Future<void> deleteWorkoutSession(String uid, String sessionId) async {}
  @override
  Future<void> finishPlannedWorkout({
    required String uid,
    required WorkoutSession session,
    required String planId,
    required String planStatus,
  }) async {}
}

class _GuestOnlyNutritionRepository implements NutritionRepository {
  @override
  Stream<List<CustomFood>> watchCustomFoods(String uid) => const Stream.empty();
  @override
  Future<void> createCustomFood(String uid, CustomFood food) async {}
  @override
  Future<void> updateCustomFood(String uid, CustomFood food) async {}
  @override
  Future<void> deleteCustomFood(String uid, String foodId) async {}
  @override
  Stream<List<MealRecord>> watchMealRecords(String uid) =>
      const Stream.empty();
  @override
  Future<void> createMealRecord(String uid, MealRecord meal) async {}
  @override
  Future<void> updateMealRecord(String uid, MealRecord meal) async {}
  @override
  Future<void> deleteMealRecord(String uid, String mealId) async {}
  @override
  Stream<List<MealPlan>> watchMealPlans(String uid) => const Stream.empty();
  @override
  Future<void> createMealPlan(String uid, MealPlan plan) async {}
  @override
  Future<void> updateMealPlan(String uid, MealPlan plan) async {}
  @override
  Future<void> deleteMealPlan(String uid, String mealPlanId) async {}
  @override
  Future<void> consumeMealPlan({
    required String uid,
    required MealRecord meal,
    required String planId,
  }) async {}
  @override
  Stream<List<FavouriteFood>> watchFavourites(String uid) =>
      const Stream.empty();
  @override
  Future<void> addFavourite(String uid, FavouriteFood favourite) async {}
  @override
  Future<void> removeFavourite(String uid, String favouriteId) async {}
}

class _GuestOnlyWeightRepository implements WeightRepository {
  @override
  Stream<List<WeightRecord>> watchWeightRecords(String uid) =>
      const Stream.empty();
  @override
  Future<void> createWeightRecord(String uid, WeightRecord record) async {}
  @override
  Future<void> updateWeightRecord(String uid, WeightRecord record) async {}
  @override
  Future<void> deleteWeightRecord(String uid, String recordId) async {}
}

class _GuestOnlyWaterRepository implements WaterRepository {
  @override
  Stream<List<WaterRecord>> watchWaterRecords(String uid) =>
      const Stream.empty();
  @override
  Future<void> createWaterRecord(String uid, WaterRecord record) async {}
  @override
  Future<void> updateWaterRecord(String uid, WaterRecord record) async {}
  @override
  Future<void> deleteWaterRecord(String uid, String recordId) async {}
  @override
  Stream<int?> watchDailyWaterTargetMl(String uid) => Stream.value(null);
  @override
  Future<void> saveDailyWaterTargetMl(String uid, int targetMl) async {}
}

class _GuestOnlySleepRepository implements SleepRepository {
  @override
  Stream<List<SleepRecord>> watchSleepRecords(String uid) =>
      const Stream.empty();
  @override
  Future<void> createSleepRecord(String uid, SleepRecord record) async {}
  @override
  Future<void> updateSleepRecord(String uid, SleepRecord record) async {}
  @override
  Future<void> deleteSleepRecord(String uid, String recordId) async {}
  @override
  Stream<int?> watchDailySleepTargetMinutes(String uid) => Stream.value(null);
  @override
  Future<void> saveDailySleepTargetMinutes(
    String uid,
    int targetMinutes,
  ) async {}
}

class _GuestOnlyGoalsRepository implements GoalsRepository {
  @override
  Stream<List<FitnessGoal>> watchGoals(String uid) => const Stream.empty();
  @override
  Future<void> createGoal(String uid, FitnessGoal goal) async {}
  @override
  Future<void> updateGoal(String uid, FitnessGoal goal) async {}
  @override
  Future<void> deleteGoal(String uid, String goalId) async {}
  @override
  Stream<List<GoalHistoryEntry>> watchGoalHistory(String uid) =>
      const Stream.empty();
  @override
  Future<void> upsertGoalHistory(String uid, GoalHistoryEntry entry) async {}
}

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/data/firestore_helpers.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../guest/models/guest_demo_data.dart';
import '../../guest/repositories/guest_demo_repository.dart';
import '../models/custom_exercise.dart';
import '../models/exercise_item.dart';
import '../models/workout_plan.dart';
import '../models/workout_session.dart';
import '../repositories/exercise_library_repository.dart';
import '../repositories/workout_repository.dart';

/// Coordinates Workout dashboard, custom exercises, workout plans, templates,
/// active workout session + rest timer, and workout history.
class WorkoutViewModel extends ChangeNotifier {
  WorkoutViewModel({
    required WorkoutRepository workoutRepository,
    required ExerciseLibraryRepository libraryRepository,
    GuestDemoRepository? guestDemoRepository,
  }) : _workoutRepo = workoutRepository,
       _libraryRepo = libraryRepository,
       _guestDemoRepo = guestDemoRepository ?? AssetGuestDemoRepository();

  final WorkoutRepository _workoutRepo;
  final ExerciseLibraryRepository _libraryRepo;
  final GuestDemoRepository _guestDemoRepo;
  final SubscriptionBag _subs = SubscriptionBag();

  String? _uid;
  bool _isGuest = false;
  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;

  List<ExerciseItem> _bundledExercises = const [];
  List<WorkoutTemplate> _templates = const [];
  List<CustomExercise> _customExercises = const [];
  List<WorkoutPlan> _plans = const [];
  List<WorkoutSession> _sessions = const [];
  GuestDemoData? _guestDemo;

  // Active session & rest timer state
  Timer? _restTimer;
  int _restRemainingSeconds = 0;
  bool _disposed = false;

  String? get uid => _uid;
  bool get isGuest => _isGuest;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;

  List<ExerciseItem> get bundledExercises => _bundledExercises;
  List<WorkoutTemplate> get templates => _templates;
  List<CustomExercise> get customExercises => _customExercises;
  List<WorkoutPlan> get plans => _plans;
  List<WorkoutSession> get sessions => _sessions;
  GuestDemoData? get guestDemo => _guestDemo;

  int get restRemainingSeconds => _restRemainingSeconds;
  bool get isRestTimerRunning =>
      _restTimer != null && _restRemainingSeconds > 0;

  bool get hasPendingWrites =>
      _customExercises.any((e) => e.syncMetadata?.hasPendingWrites == true) ||
      _plans.any((p) => p.syncMetadata?.hasPendingWrites == true) ||
      _sessions.any((s) => s.syncMetadata?.hasPendingWrites == true);

  WorkoutSession? get activeSession {
    for (final s in _sessions) {
      if (s.status == 'in_progress') return s;
    }
    return null;
  }

  List<WorkoutPlan> get todaysPlans {
    final today = FitPulseDateTime.formatLocalDate(DateTime.now());
    return _plans.where((p) => p.scheduledDate == today).toList();
  }

  List<WorkoutPlan> get upcomingPlans {
    final today = FitPulseDateTime.formatLocalDate(DateTime.now());
    return _plans
        .where(
          (p) =>
              p.scheduledDate.compareTo(today) > 0 && p.status == 'scheduled',
        )
        .toList();
  }

  List<WorkoutSession> get recentSessions => _sessions.take(5).toList();

  int get completedWorkoutsCount =>
      _sessions.where((s) => s.status == 'completed').length;

  int get totalCompletedDurationSeconds => _sessions
      .where(
        (s) => s.status == 'completed' || s.status == 'partially_completed',
      )
      .fold<int>(0, (sum, s) => sum + s.durationSeconds);

  /// Rebinds the ViewModel when auth state changes, clearing all previous user state.
  Future<void> bindSession({
    required String? uid,
    required bool isGuest,
  }) async {
    if (_uid == uid && _isGuest == isGuest && _bundledExercises.isNotEmpty) {
      return;
    }
    await _subs.clear();
    stopRestTimer();
    _uid = uid;
    _isGuest = isGuest;
    _customExercises = const [];
    _plans = const [];
    _sessions = const [];
    _guestDemo = null;
    _errorMessage = null;
    await load();
  }

  Future<void> load() async {
    _isLoading = true;
    _errorMessage = null;
    _safeNotify();
    try {
      _bundledExercises = await _libraryRepo.getExercises();
      _templates = await _libraryRepo.getWorkoutTemplates();
      if (_isGuest) {
        _guestDemo = await _guestDemoRepo.getDemoData();
      } else if (_uid != null && _uid!.isNotEmpty) {
        await _subs.clear();
        final currentUid = _uid!;
        _subs.add(
          _workoutRepo
              .watchCustomExercises(currentUid)
              .listen(
                (list) {
                  if (_uid != currentUid) return;
                  _customExercises = list;
                  _safeNotify();
                },
                onError: (Object e) {
                  _errorMessage = RepositoryErrorMapper.map(e).message;
                  _safeNotify();
                },
              ),
        );
        _subs.add(
          _workoutRepo
              .watchWorkoutPlans(currentUid)
              .listen(
                (list) {
                  if (_uid != currentUid) return;
                  _plans = list;
                  _safeNotify();
                },
                onError: (Object e) {
                  _errorMessage = RepositoryErrorMapper.map(e).message;
                  _safeNotify();
                },
              ),
        );
        _subs.add(
          _workoutRepo
              .watchWorkoutSessions(currentUid)
              .listen(
                (list) {
                  if (_uid != currentUid) return;
                  _sessions = list;
                  _safeNotify();
                },
                onError: (Object e) {
                  _errorMessage = RepositoryErrorMapper.map(e).message;
                  _safeNotify();
                },
              ),
        );
      }
    } catch (e) {
      _errorMessage = RepositoryErrorMapper.map(e).message;
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  String _requireUid() => FirestoreUserScope.requireUid(_uid);

  Future<void> _runMutation(Future<void> Function(String uid) action) async {
    if (_isSaving) return;
    _isSaving = true;
    _errorMessage = null;
    _safeNotify();
    try {
      final currentUid = _requireUid();
      await action(currentUid);
    } catch (e) {
      _errorMessage = RepositoryErrorMapper.map(e).message;
      rethrow;
    } finally {
      _isSaving = false;
      _safeNotify();
    }
  }

  Future<void> saveCustomExercise({
    String? existingId,
    required String name,
    required String muscleGroup,
    required String trackingType,
    String? equipment,
    required String difficulty,
    String? description,
    String? notes,
  }) async {
    final id = existingId ?? FirestoreUserScope.generateStableId('ex');
    final model = CustomExercise.validated(
      exerciseId: id,
      name: name,
      muscleGroup: muscleGroup,
      trackingType: trackingType,
      equipment: equipment,
      difficulty: difficulty,
      description: description,
      notes: notes,
    );
    await _runMutation((uid) async {
      if (existingId == null) {
        await _workoutRepo.createCustomExercise(uid, model);
      } else {
        await _workoutRepo.updateCustomExercise(uid, model);
      }
    });
  }

  Future<void> deleteCustomExercise(String exerciseId) =>
      _runMutation((uid) => _workoutRepo.deleteCustomExercise(uid, exerciseId));

  Future<void> saveWorkoutPlan({
    String? existingPlanId,
    required String workoutName,
    required String scheduledDate,
    required String location,
    required String difficulty,
    required int estimatedDurationMinutes,
    required List<WorkoutPlanExercise> exercises,
    String? notes,
    String status = 'scheduled',
    String? sourceTemplateId,
  }) async {
    final id = existingPlanId ?? FirestoreUserScope.generateStableId('plan');
    final plan = WorkoutPlan.validated(
      planId: id,
      workoutName: workoutName,
      scheduledDate: scheduledDate,
      location: location,
      difficulty: difficulty,
      estimatedDurationMinutes: estimatedDurationMinutes,
      exercises: exercises,
      notes: notes,
      status: status,
      sourceTemplateId: sourceTemplateId,
    );
    await _runMutation((uid) async {
      if (existingPlanId == null) {
        await _workoutRepo.createWorkoutPlan(uid, plan);
      } else {
        await _workoutRepo.updateWorkoutPlan(uid, plan);
      }
    });
  }

  Future<WorkoutPlan> createPlanFromTemplate(
    WorkoutTemplate template, {
    required String scheduledDate,
  }) async {
    final id = FirestoreUserScope.generateStableId('plan');
    final plan = WorkoutPlan.fromTemplate(
      template: template,
      planId: id,
      scheduledDate: scheduledDate,
    );
    await _runMutation((uid) => _workoutRepo.createWorkoutPlan(uid, plan));
    return plan;
  }

  Future<WorkoutPlan> copyWorkoutPlan(
    WorkoutPlan source, {
    required String scheduledDate,
  }) async {
    final id = FirestoreUserScope.generateStableId('plan');
    final copy = source.copyWith(
      planId: id,
      workoutName: '${source.workoutName} (Copy)',
      scheduledDate: scheduledDate,
      status: 'scheduled',
    );
    await _runMutation((uid) => _workoutRepo.createWorkoutPlan(uid, copy));
    return copy;
  }

  Future<void> deleteWorkoutPlan(String planId) =>
      _runMutation((uid) => _workoutRepo.deleteWorkoutPlan(uid, planId));

  /// Starts a workout from [plan] or standalone [exercises], preventing
  /// duplicate `in_progress` sessions.
  Future<WorkoutSession> startSession({
    WorkoutPlan? plan,
    String? standaloneName,
    List<WorkoutPlanExercise>? standaloneExercises,
  }) async {
    if (activeSession != null) {
      throw const RepositoryFailure(
        'active-session-exists',
        'A workout session is already in progress. Finish or cancel it first.',
      );
    }
    final exercises = plan?.exercises ?? standaloneExercises ?? const [];
    if (exercises.isEmpty) {
      throw const RepositoryFailure(
        'empty-exercises',
        'Add at least one exercise to start a workout.',
      );
    }
    final session = WorkoutSession.validated(
      sessionId: FirestoreUserScope.generateStableId('sess'),
      planId: plan?.planId,
      workoutName: plan?.workoutName ?? (standaloneName ?? 'Quick Workout'),
      startedAt: DateTime.now(),
      durationSeconds: 0,
      exerciseRecords: exercises
          .map(WorkoutExerciseRecord.fromPlanExercise)
          .toList(),
      totalExercises: exercises.length,
      completedExercises: 0,
      status: 'in_progress',
    );
    await _runMutation(
      (uid) => _workoutRepo.createWorkoutSession(uid, session),
    );
    return session;
  }

  Future<void> updateActiveSession(WorkoutSession updated) =>
      _runMutation((uid) => _workoutRepo.updateWorkoutSession(uid, updated));

  Future<void> finishSession({
    required WorkoutSession session,
    required String status,
    required int durationSeconds,
    String? notes,
  }) async {
    stopRestTimer();
    final now = DateTime.now();
    final completedAt = now.isBefore(session.startedAt)
        ? session.startedAt
        : now;
    final completedCount = session.exerciseRecords
        .where((e) => e.completed)
        .length;
    final finished = session.copyWith(
      status: status,
      completedAt: completedAt,
      durationSeconds: durationSeconds,
      completedExercises: completedCount,
      notes: notes,
    );
    await _runMutation((uid) async {
      if (finished.planId != null &&
          (status == 'completed' ||
              status == 'partially_completed' ||
              status == 'skipped' ||
              status == 'cancelled')) {
        final planStatus = status == 'partially_completed'
            ? 'completed'
            : status;
        await _workoutRepo.finishPlannedWorkout(
          uid: uid,
          session: finished,
          planId: finished.planId!,
          planStatus: planStatus,
        );
      } else {
        await _workoutRepo.updateWorkoutSession(uid, finished);
      }
    });
  }

  Future<void> updateHistoricalSession(WorkoutSession session) =>
      _runMutation((uid) => _workoutRepo.updateWorkoutSession(uid, session));

  Future<void> deleteSession(String sessionId) =>
      _runMutation((uid) => _workoutRepo.deleteWorkoutSession(uid, sessionId));

  void startRestTimer(int seconds) {
    stopRestTimer();
    if (seconds <= 0) return;
    _restRemainingSeconds = seconds;
    _safeNotify();
    _restTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_restRemainingSeconds <= 1) {
        stopRestTimer();
      } else {
        _restRemainingSeconds -= 1;
        _safeNotify();
      }
    });
  }

  void stopRestTimer() {
    _restTimer?.cancel();
    _restTimer = null;
    if (_restRemainingSeconds != 0) {
      _restRemainingSeconds = 0;
      _safeNotify();
    }
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _restTimer?.cancel();
    _subs.clear();
    super.dispose();
  }
}

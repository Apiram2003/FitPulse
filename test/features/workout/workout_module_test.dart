import 'dart:async';

import 'package:fitpulse/core/data/firestore_helpers.dart';
import 'package:fitpulse/core/routes/app_routes.dart';
import 'package:fitpulse/core/routes/route_guard.dart';
import 'package:fitpulse/core/theme/app_theme.dart';
import 'package:fitpulse/core/utils/date_time_utils.dart';
import 'package:fitpulse/features/workout/models/custom_exercise.dart';
import 'package:fitpulse/features/workout/models/workout_plan.dart';
import 'package:fitpulse/features/workout/models/workout_session.dart';
import 'package:fitpulse/features/workout/repositories/exercise_library_repository.dart';
import 'package:fitpulse/features/workout/repositories/workout_repository.dart';
import 'package:fitpulse/features/workout/viewmodels/workout_viewmodel.dart';
import 'package:fitpulse/features/workout/views/active_workout_screen.dart';
import 'package:fitpulse/features/workout/views/exercise_library_screen.dart';
import 'package:fitpulse/features/workout/views/workout_dashboard_tab.dart';
import 'package:fitpulse/features/workout/views/workout_history_screen.dart';
import 'package:fitpulse/features/workout/views/workout_plan_editor_screen.dart';
import 'package:fitpulse/features/workout/views/workout_templates_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeWorkoutRepository implements WorkoutRepository {
  final Map<String, Map<String, CustomExercise>> _exercisesByUid = {};
  final Map<String, Map<String, WorkoutPlan>> _plansByUid = {};
  final Map<String, Map<String, WorkoutSession>> _sessionsByUid = {};

  final _exCtrl = StreamController<void>.broadcast();
  final _planCtrl = StreamController<void>.broadcast();
  final _sessCtrl = StreamController<void>.broadcast();

  Stream<List<T>> _watch<T>(
    StreamController<void> ctrl,
    List<T> Function() read,
  ) {
    return Stream.multi((emitter) {
      emitter.add(read());
      final sub = ctrl.stream.listen((_) {
        if (!emitter.isClosed) emitter.add(read());
      });
      emitter.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<CustomExercise>> watchCustomExercises(String uid) =>
      _watch(_exCtrl, () => _exercisesByUid[uid]?.values.toList() ?? []);

  @override
  Future<void> createCustomExercise(String uid, CustomExercise exercise) async {
    _exercisesByUid.putIfAbsent(uid, () => {})[exercise.exerciseId] = exercise;
    _exCtrl.add(null);
  }

  @override
  Future<void> updateCustomExercise(String uid, CustomExercise exercise) async {
    _exercisesByUid.putIfAbsent(uid, () => {})[exercise.exerciseId] = exercise;
    _exCtrl.add(null);
  }

  @override
  Future<void> deleteCustomExercise(String uid, String exerciseId) async {
    _exercisesByUid[uid]?.remove(exerciseId);
    _exCtrl.add(null);
  }

  @override
  Stream<List<WorkoutPlan>> watchWorkoutPlans(String uid) =>
      _watch(_planCtrl, () => _plansByUid[uid]?.values.toList() ?? []);

  @override
  Future<void> createWorkoutPlan(String uid, WorkoutPlan plan) async {
    _plansByUid.putIfAbsent(uid, () => {})[plan.planId] = plan;
    _planCtrl.add(null);
  }

  @override
  Future<void> updateWorkoutPlan(String uid, WorkoutPlan plan) async {
    _plansByUid.putIfAbsent(uid, () => {})[plan.planId] = plan;
    _planCtrl.add(null);
  }

  @override
  Future<void> deleteWorkoutPlan(String uid, String planId) async {
    _plansByUid[uid]?.remove(planId);
    _planCtrl.add(null);
  }

  @override
  Stream<List<WorkoutSession>> watchWorkoutSessions(String uid) =>
      _watch(_sessCtrl, () => _sessionsByUid[uid]?.values.toList() ?? []);

  @override
  Future<void> createWorkoutSession(String uid, WorkoutSession session) async {
    _sessionsByUid.putIfAbsent(uid, () => {})[session.sessionId] = session;
    _sessCtrl.add(null);
  }

  @override
  Future<void> updateWorkoutSession(String uid, WorkoutSession session) async {
    _sessionsByUid.putIfAbsent(uid, () => {})[session.sessionId] = session;
    _sessCtrl.add(null);
  }

  @override
  Future<void> deleteWorkoutSession(String uid, String sessionId) async {
    _sessionsByUid[uid]?.remove(sessionId);
    _sessCtrl.add(null);
  }

  @override
  Future<void> finishPlannedWorkout({
    required String uid,
    required WorkoutSession session,
    required String planId,
    required String planStatus,
  }) async {
    _sessionsByUid.putIfAbsent(uid, () => {})[session.sessionId] = session;
    final existing = _plansByUid[uid]?[planId];
    if (existing != null) {
      _plansByUid[uid]![planId] = existing.copyWith(status: planStatus);
    }
    _sessCtrl.add(null);
    _planCtrl.add(null);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Workout models & validation', () {
    test(
      'CustomExercise validates enum values and serializes audit fields',
      () {
        final ex = CustomExercise.validated(
          exerciseId: 'ex_1',
          name: 'Landmine Press',
          muscleGroup: 'shoulders',
          trackingType: 'strength',
          difficulty: 'intermediate',
        );
        expect(ex.toCreateMap()['exerciseId'], 'ex_1');
        expect(ex.toUpdateMap().containsKey('exerciseId'), isFalse);

        expect(
          () => CustomExercise.validated(
            exerciseId: 'ex_2',
            name: 'Bad',
            muscleGroup: 'core',
            trackingType: 'invalid_type',
            difficulty: 'beginner',
          ),
          throwsFormatException,
        );
      },
    );

    test('WorkoutPlanExercise enforces tracking-type-specific targets', () {
      final strength = WorkoutPlanExercise.validated(
        exerciseId: 'ex_1',
        name: 'Bench',
        trackingType: 'strength',
        targetSets: 3,
        targetReps: 8,
        targetWeightKg: 50,
      );
      expect(strength.toMap()['targetSets'], 3);

      expect(
        () => WorkoutPlanExercise.validated(
          exerciseId: 'ex_2',
          name: 'Plank',
          trackingType: 'time_based',
          targetDurationSeconds: 0,
        ),
        throwsFormatException,
      );
      expect(
        () => WorkoutPlanExercise.validated(
          exerciseId: 'ex_3',
          name: 'Run',
          trackingType: 'cardio',
        ),
        throwsFormatException,
      );
    });

    test(
      'WorkoutSession rejects completedAt < startedAt and completed > total',
      () {
        final start = DateTime(2026, 12, 17, 10, 0);
        expect(
          () => WorkoutSession.validated(
            sessionId: 's1',
            workoutName: 'Morning',
            startedAt: start,
            completedAt: start.subtract(const Duration(minutes: 1)),
            durationSeconds: 60,
            exerciseRecords: const [],
            totalExercises: 1,
            completedExercises: 0,
            status: 'completed',
          ),
          throwsFormatException,
        );
        expect(
          () => WorkoutSession.validated(
            sessionId: 's2',
            workoutName: 'Morning',
            startedAt: start,
            durationSeconds: 60,
            exerciseRecords: const [],
            totalExercises: 1,
            completedExercises: 2,
            status: 'completed',
          ),
          throwsFormatException,
        );
      },
    );
  });

  group('WorkoutViewModel CRUD, lifecycle, snapshots & isolation', () {
    test('supports custom exercise CRUD, template conversion, atomic session completion & stats', () async {
      final repo = _FakeWorkoutRepository();
      final vm = WorkoutViewModel(
        workoutRepository: repo,
        libraryRepository: AssetExerciseLibraryRepository(),
      );
      await vm.bindSession(uid: 'user_a', isGuest: false);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Custom exercise CRUD + snapshot preservation
      await vm.saveCustomExercise(
        name: 'Bulgarian Split Squat',
        muscleGroup: 'legs',
        trackingType: 'strength',
        difficulty: 'intermediate',
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.customExercises.length, 1);
      final custom = vm.customExercises.first;

      await vm.saveWorkoutPlan(
        workoutName: 'Leg Day',
        scheduledDate: FitPulseDateTime.formatLocalDate(DateTime.now()),
        location: 'home',
        difficulty: 'intermediate',
        estimatedDurationMinutes: 30,
        exercises: [
          WorkoutPlanExercise.validated(
            exerciseId: custom.exerciseId,
            name: custom.name,
            trackingType: custom.trackingType,
            targetSets: 3,
            targetReps: 10,
            targetWeightKg: 12,
          ),
        ],
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.plans.length, 1);

      // Delete custom exercise -> plan snapshot remains intact
      await vm.deleteCustomExercise(custom.exerciseId);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.customExercises, isEmpty);
      expect(vm.plans.first.exercises.first.name, 'Bulgarian Split Squat');

      // Template conversion & copy
      final tpl = vm.templates.first;
      final fromTpl = await vm.createPlanFromTemplate(
        tpl,
        scheduledDate: '2026-12-20',
      );
      await vm.copyWorkoutPlan(fromTpl, scheduledDate: '2026-12-21');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.plans.length, 3);

      // Start session + duplicate active session prevention
      final session = await vm.startSession(plan: vm.plans.first);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.activeSession, isNotNull);
      await expectLater(
        () => vm.startSession(plan: vm.plans.last),
        throwsA(isA<RepositoryFailure>()),
      );

      // Rest timer
      vm.startRestTimer(30);
      expect(vm.isRestTimerRunning, isTrue);
      expect(vm.restRemainingSeconds, 30);
      vm.stopRestTimer();
      expect(vm.isRestTimerRunning, isFalse);

      // Finish planned workout atomically
      await vm.finishSession(
        session: session,
        status: 'completed',
        durationSeconds: 1200,
        notes: 'Felt strong',
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.activeSession, isNull);
      expect(vm.completedWorkoutsCount, 1);
      expect(vm.totalCompletedDurationSeconds, 1200);
      expect(
        vm.plans.firstWhere((p) => p.planId == vm.plans.first.planId).status,
        'completed',
      );

      // Delete session removes it from calculated stats
      await vm.deleteSession(session.sessionId);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.completedWorkoutsCount, 0);
      expect(vm.totalCompletedDurationSeconds, 0);

      // Account switch clears previous user's state
      await vm.bindSession(uid: 'user_b', isGuest: false);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.plans, isEmpty);
      expect(vm.sessions, isEmpty);
      vm.dispose();
    });
  });

  group('Workout UI, guest restrictions & responsiveness', () {
    test('RouteGuard protects workoutHistory for eligible users only', () {
      expect(
        RouteGuard.allows(AppRoutes.workoutTemplates, AccessState.guest),
        isTrue,
      );
      expect(
        RouteGuard.allows(AppRoutes.workoutHistory, AccessState.guest),
        isFalse,
      );
      expect(
        RouteGuard.allows(AppRoutes.workoutHistory, AccessState.eligible),
        isTrue,
      );
    });

    testWidgets(
      'Guest sees fictional sample & Account required on restricted actions',
      (t) async {
        final vm = WorkoutViewModel(
          workoutRepository: _FakeWorkoutRepository(),
          libraryRepository: AssetExerciseLibraryRepository(),
        );
        await t.runAsync(() => vm.bindSession(uid: null, isGuest: true));
        await t.pumpWidget(
          ChangeNotifierProvider.value(
            value: vm,
            child: const MaterialApp(
              home: Scaffold(body: WorkoutDashboardTab()),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Sample Guest Data (Fictional)'), findsOneWidget);
        expect(find.text('Workout plans'), findsOneWidget);

        await t.tap(find.text('Create Workout Plan'));
        await t.pumpAndSettle();
        expect(find.text('Account required'), findsOneWidget);
        vm.dispose();
      },
    );

    testWidgets(
      'Authenticated Workout screens render in Dark mode at 320x568 with 2.0x text scale',
      (t) async {
        t.view.physicalSize = const Size(320, 568);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        t.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);

        final vm = WorkoutViewModel(
          workoutRepository: _FakeWorkoutRepository(),
          libraryRepository: AssetExerciseLibraryRepository(),
        );
        await t.runAsync(() => vm.bindSession(uid: 'u1', isGuest: false));
        await t.pumpWidget(
          ChangeNotifierProvider.value(
            value: vm,
            child: MaterialApp(
              theme: AppTheme.dark,
              home: const Scaffold(body: WorkoutDashboardTab()),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Workout plans'), findsOneWidget);
        expect(t.takeException(), isNull);

        await t.pumpWidget(
          ChangeNotifierProvider.value(
            value: vm,
            child: MaterialApp(
              theme: AppTheme.dark,
              home: const WorkoutTemplatesScreen(),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Workout Templates'), findsOneWidget);
        expect(t.takeException(), isNull);

        await t.pumpWidget(
          ChangeNotifierProvider.value(
            value: vm,
            child: MaterialApp(
              theme: AppTheme.dark,
              home: const WorkoutPlanEditorScreen(),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Create Workout Plan'), findsOneWidget);
        expect(t.takeException(), isNull);

        final session = WorkoutSession.validated(
          sessionId: 's_ui',
          workoutName: 'Demo Session',
          startedAt: DateTime.now(),
          durationSeconds: 0,
          exerciseRecords: [
            const WorkoutExerciseRecord(
              exerciseId: 'ex_push_up',
              name: 'Push-Up',
              trackingType: 'bodyweight',
              setRecords: [WorkoutSetRecord(setNumber: 1, reps: 10)],
              restSeconds: 30,
            ),
          ],
          totalExercises: 1,
          completedExercises: 0,
          status: 'in_progress',
        );
        await t.pumpWidget(
          ChangeNotifierProvider.value(
            value: vm,
            child: MaterialApp(
              theme: AppTheme.dark,
              home: ActiveWorkoutScreen(initialSession: session),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Demo Session'), findsOneWidget);
        expect(t.takeException(), isNull);

        await t.pumpWidget(
          ChangeNotifierProvider.value(
            value: vm,
            child: MaterialApp(
              theme: AppTheme.dark,
              home: const WorkoutHistoryScreen(),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Workout History'), findsOneWidget);
        expect(t.takeException(), isNull);
        vm.dispose();
      },
    );

    testWidgets('ExerciseLibraryScreen creates custom exercise via dialog', (
      t,
    ) async {
      final vm = WorkoutViewModel(
        workoutRepository: _FakeWorkoutRepository(),
        libraryRepository: AssetExerciseLibraryRepository(),
      );
      await t.runAsync(() => vm.bindSession(uid: 'u1', isGuest: false));
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: const MaterialApp(home: ExerciseLibraryScreen()),
        ),
      );
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pumpAndSettle();

      await t.tap(find.byTooltip('Add Custom Exercise'));
      await t.pumpAndSettle();
      await t.enterText(
        find.widgetWithText(TextField, 'Exercise name'),
        'Goblet Pause Squat',
      );
      await t.tap(find.text('Save'));
      await t.pump();
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pumpAndSettle();

      expect(find.text('Goblet Pause Squat'), findsOneWidget);
      expect(t.takeException(), isNull);
      vm.dispose();
    });
  });
}

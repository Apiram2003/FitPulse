import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/routes/app_router.dart';
import 'core/routes/route_guard.dart';
import 'core/services/firebase_initialisation_service.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/viewmodels/auth_session_controller.dart';
import 'features/settings/repositories/theme_preferences_repository.dart';
import 'features/settings/viewmodels/theme_viewmodel.dart';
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
  });
  final FirebaseInitialisationService? firebase;
  final ThemeViewModel? initializedTheme;
  final AuthSessionController? authSession;
  final WorkoutViewModel? workoutViewModel;

  @override
  State<FitPulseApp> createState() => _FitPulseAppState();
}

class _FitPulseAppState extends State<FitPulseApp> {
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

  @override
  void initState() {
    super.initState();
    widget.authSession?.addListener(_syncWorkoutSession);
    if (widget.authSession != null || widget.workoutViewModel != null) {
      Future.microtask(_syncWorkoutSession);
    }
  }

  @override
  void dispose() {
    widget.authSession?.removeListener(_syncWorkoutSession);
    if (widget.workoutViewModel == null) {
      _workoutVm.dispose();
    }
    super.dispose();
  }

  void _syncWorkoutSession() {
    final s = widget.authSession;
    final eligible = s?.accessState == AccessState.eligible;
    final guest = s == null || s.accessState == AccessState.guest;
    _workoutVm.bindSession(uid: eligible ? s?.user?.uid : null, isGuest: guest);
  }

  @override
  Widget build(BuildContext context) {
    final app = ChangeNotifierProvider(
      create: (_) =>
          widget.initializedTheme ??
          ThemeViewModel(ThemePreferencesRepository()),
      child: Consumer<ThemeViewModel>(
        builder: (_, vm, child) => MaterialApp(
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
    Widget root = ChangeNotifierProvider.value(value: _workoutVm, child: app);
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

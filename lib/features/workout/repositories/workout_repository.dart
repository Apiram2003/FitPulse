import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../core/data/firestore_helpers.dart';
import '../models/custom_exercise.dart';
import '../models/workout_plan.dart';
import '../models/workout_session.dart';

/// UID-scoped repository contract for user custom exercises, workout plans,
/// and workout sessions.
abstract class WorkoutRepository {
  Stream<List<CustomExercise>> watchCustomExercises(String uid);
  Future<void> createCustomExercise(String uid, CustomExercise exercise);
  Future<void> updateCustomExercise(String uid, CustomExercise exercise);
  Future<void> deleteCustomExercise(String uid, String exerciseId);

  Stream<List<WorkoutPlan>> watchWorkoutPlans(String uid);
  Future<void> createWorkoutPlan(String uid, WorkoutPlan plan);
  Future<void> updateWorkoutPlan(String uid, WorkoutPlan plan);
  Future<void> deleteWorkoutPlan(String uid, String planId);

  Stream<List<WorkoutSession>> watchWorkoutSessions(String uid);
  Future<void> createWorkoutSession(String uid, WorkoutSession session);
  Future<void> updateWorkoutSession(String uid, WorkoutSession session);
  Future<void> deleteWorkoutSession(String uid, String sessionId);

  /// Atomically saves [session] and updates the linked [planId] status when
  /// finishing a planned workout.
  Future<void> finishPlannedWorkout({
    required String uid,
    required WorkoutSession session,
    required String planId,
    required String planStatus,
  });
}

class FirestoreWorkoutRepository implements WorkoutRepository {
  FirestoreWorkoutRepository({FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;
  bool get _hasFirestore =>
      _firestoreOverride != null || Firebase.apps.isNotEmpty;
  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _exercisesCol(String uid) =>
      FirestoreUserScope.userSubcollection(_firestore, uid, 'custom_exercises');

  CollectionReference<Map<String, dynamic>> _plansCol(String uid) =>
      FirestoreUserScope.userSubcollection(_firestore, uid, 'workout_plans');

  CollectionReference<Map<String, dynamic>> _sessionsCol(String uid) =>
      FirestoreUserScope.userSubcollection(_firestore, uid, 'workout_sessions');

  @override
  Stream<List<CustomExercise>> watchCustomExercises(String uid) {
    if (!_hasFirestore) return Stream.value(const []);
    return _exercisesCol(uid)
        .orderBy('name')
        .snapshots(includeMetadataChanges: true)
        .map((snap) => snap.docs.map(CustomExercise.fromFirestore).toList());
  }

  @override
  Future<void> createCustomExercise(String uid, CustomExercise exercise) async {
    try {
      await _exercisesCol(uid)
          .doc(exercise.exerciseId)
          .set(exercise.toCreateMap());
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> updateCustomExercise(String uid, CustomExercise exercise) async {
    try {
      await _exercisesCol(uid)
          .doc(exercise.exerciseId)
          .update(exercise.toUpdateMap());
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> deleteCustomExercise(String uid, String exerciseId) async {
    try {
      await _exercisesCol(uid).doc(exerciseId).delete();
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Stream<List<WorkoutPlan>> watchWorkoutPlans(String uid) {
    if (!_hasFirestore) return Stream.value(const []);
    return _plansCol(uid)
        .orderBy('scheduledDate')
        .snapshots(includeMetadataChanges: true)
        .map((snap) => snap.docs.map(WorkoutPlan.fromFirestore).toList());
  }

  @override
  Future<void> createWorkoutPlan(String uid, WorkoutPlan plan) async {
    try {
      await _plansCol(uid).doc(plan.planId).set(plan.toCreateMap());
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> updateWorkoutPlan(String uid, WorkoutPlan plan) async {
    try {
      await _plansCol(uid).doc(plan.planId).update(plan.toUpdateMap());
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> deleteWorkoutPlan(String uid, String planId) async {
    try {
      await _plansCol(uid).doc(planId).delete();
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Stream<List<WorkoutSession>> watchWorkoutSessions(String uid) {
    if (!_hasFirestore) return Stream.value(const []);
    return _sessionsCol(uid)
        .orderBy('startedAt', descending: true)
        .snapshots(includeMetadataChanges: true)
        .map((snap) => snap.docs.map(WorkoutSession.fromFirestore).toList());
  }

  @override
  Future<void> createWorkoutSession(String uid, WorkoutSession session) async {
    try {
      await _sessionsCol(uid).doc(session.sessionId).set(session.toCreateMap());
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> updateWorkoutSession(String uid, WorkoutSession session) async {
    try {
      await _sessionsCol(uid)
          .doc(session.sessionId)
          .update(session.toUpdateMap());
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> deleteWorkoutSession(String uid, String sessionId) async {
    try {
      await _sessionsCol(uid).doc(sessionId).delete();
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> finishPlannedWorkout({
    required String uid,
    required WorkoutSession session,
    required String planId,
    required String planStatus,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.update(
        _sessionsCol(uid).doc(session.sessionId),
        session.toUpdateMap(),
      );
      batch.update(_plansCol(uid).doc(planId), {
        'status': planStatus,
        ...FirestoreUserScope.auditUpdateTimestamp(),
      });
      await batch.commit();
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }
}

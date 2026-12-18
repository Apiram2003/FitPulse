import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../core/data/firestore_helpers.dart';
import '../models/fitness_goal.dart';

/// UID-scoped repository contract for M07.7 Fitness Goals & Goal History.
abstract class GoalsRepository {
  Stream<List<FitnessGoal>> watchGoals(String uid);
  Future<void> createGoal(String uid, FitnessGoal goal);
  Future<void> updateGoal(String uid, FitnessGoal goal);
  Future<void> deleteGoal(String uid, String goalId);

  Stream<List<GoalHistoryEntry>> watchGoalHistory(String uid);
  Future<void> upsertGoalHistory(String uid, GoalHistoryEntry entry);
}

class FirestoreGoalsRepository implements GoalsRepository {
  FirestoreGoalsRepository({FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  static const Duration _offlineFallbackTimeout = Duration(seconds: 2);

  final FirebaseFirestore? _firestoreOverride;
  bool get _hasFirestore =>
      _firestoreOverride != null || Firebase.apps.isNotEmpty;
  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  void Function(Object error)? onAsyncWriteError;

  CollectionReference<Map<String, dynamic>> _goalsCol(String uid) =>
      FirestoreUserScope.userSubcollection(_firestore, uid, 'fitness_goals');

  CollectionReference<Map<String, dynamic>> _historyCol(String uid) =>
      FirestoreUserScope.userSubcollection(_firestore, uid, 'goal_history');

  Future<bool> _awaitWrite(Future<void> write) async {
    var timedOut = false;
    await write.timeout(
      _offlineFallbackTimeout,
      onTimeout: () {
        timedOut = true;
      },
    );
    if (timedOut) {
      unawaited(
        write.then<void>(
          (_) {},
          onError: (Object e, StackTrace _) {
            onAsyncWriteError?.call(RepositoryErrorMapper.map(e));
          },
        ),
      );
      return false;
    }
    return true;
  }

  @override
  Stream<List<FitnessGoal>> watchGoals(String uid) {
    if (!_hasFirestore) return Stream.value(const []);
    return _goalsCol(uid)
        .orderBy('startDate', descending: true)
        .snapshots(includeMetadataChanges: true)
        .map((snap) => snap.docs.map(FitnessGoal.fromFirestore).toList());
  }

  @override
  Future<void> createGoal(String uid, FitnessGoal goal) async {
    try {
      await _awaitWrite(
        _goalsCol(uid).doc(goal.goalId).set(goal.toCreateMap()),
      );
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> updateGoal(String uid, FitnessGoal goal) async {
    try {
      await _awaitWrite(
        _goalsCol(uid).doc(goal.goalId).update(goal.toUpdateMap()),
      );
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> deleteGoal(String uid, String goalId) async {
    try {
      await _awaitWrite(_goalsCol(uid).doc(goalId).delete());
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Stream<List<GoalHistoryEntry>> watchGoalHistory(String uid) {
    if (!_hasFirestore) return Stream.value(const []);
    return _historyCol(uid)
        .orderBy('recordDate', descending: true)
        .snapshots(includeMetadataChanges: true)
        .map((snap) => snap.docs.map(GoalHistoryEntry.fromFirestore).toList());
  }

  @override
  Future<void> upsertGoalHistory(String uid, GoalHistoryEntry entry) async {
    try {
      final doc = _historyCol(uid).doc(entry.historyId);
      final existing = await doc
          .get(const GetOptions(source: Source.cache))
          .catchError((_) => doc.get());
      if (existing.exists) {
        await _awaitWrite(doc.update(entry.toRecalculateUpdateMap()));
      } else {
        await _awaitWrite(doc.set(entry.toCreateMap()));
      }
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }
}

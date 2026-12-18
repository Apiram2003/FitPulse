import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../core/data/firestore_helpers.dart';
import '../../../core/utils/date_time_utils.dart';
import '../models/sleep_record.dart';

/// UID-scoped repository contract for M07.6 Sleep Tracking.
abstract class SleepRepository {
  Stream<List<SleepRecord>> watchSleepRecords(String uid);
  Future<void> createSleepRecord(String uid, SleepRecord record);
  Future<void> updateSleepRecord(String uid, SleepRecord record);
  Future<void> deleteSleepRecord(String uid, String recordId);

  Stream<int?> watchDailySleepTargetMinutes(String uid);
  Future<void> saveDailySleepTargetMinutes(String uid, int targetMinutes);
}

class FirestoreSleepRepository implements SleepRepository {
  FirestoreSleepRepository({FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  static const String dailySleepGoalId = 'goal_daily_sleep';
  static const Duration _offlineFallbackTimeout = Duration(seconds: 2);

  final FirebaseFirestore? _firestoreOverride;
  bool get _hasFirestore =>
      _firestoreOverride != null || Firebase.apps.isNotEmpty;
  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  void Function(Object error)? onAsyncWriteError;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      FirestoreUserScope.userSubcollection(_firestore, uid, 'sleep_records');

  DocumentReference<Map<String, dynamic>> _goalDoc(String uid) =>
      FirestoreUserScope.userSubcollection(_firestore, uid, 'fitness_goals')
          .doc(dailySleepGoalId);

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
  Stream<List<SleepRecord>> watchSleepRecords(String uid) {
    if (!_hasFirestore) return Stream.value(const []);
    return _col(uid)
        .orderBy('wakeUpTime', descending: true)
        .snapshots(includeMetadataChanges: true)
        .map((snap) => snap.docs.map(SleepRecord.fromFirestore).toList());
  }

  @override
  Future<void> createSleepRecord(String uid, SleepRecord record) async {
    try {
      await _awaitWrite(
        _col(uid).doc(record.recordId).set(record.toCreateMap()),
      );
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> updateSleepRecord(String uid, SleepRecord record) async {
    try {
      await _awaitWrite(
        _col(uid).doc(record.recordId).update(record.toUpdateMap()),
      );
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> deleteSleepRecord(String uid, String recordId) async {
    try {
      await _awaitWrite(_col(uid).doc(recordId).delete());
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Stream<int?> watchDailySleepTargetMinutes(String uid) {
    if (!_hasFirestore) return Stream.value(null);
    return _goalDoc(uid).snapshots(includeMetadataChanges: true).map((doc) {
      if (!doc.exists) return null;
      final data = doc.data();
      if (data == null) return null;
      if (data['status'] == 'paused') return null;
      return (data['targetValue'] as num?)?.round();
    });
  }

  @override
  Future<void> saveDailySleepTargetMinutes(
    String uid,
    int targetMinutes,
  ) async {
    try {
      final doc = _goalDoc(uid);
      final existing = await doc.get(const GetOptions(source: Source.cache))
          .catchError((_) => doc.get());
      final nowDate = FitPulseDateTime.formatLocalDate(DateTime.now());
      if (existing.exists) {
        await _awaitWrite(
          doc.update({
            'goalName': 'Daily Sleep Target',
            'category': 'sleep',
            'metricType': 'sleep_minutes',
            'comparisonType': 'minimum',
            'targetValue': targetMinutes,
            'unit': 'min',
            'frequency': 'daily',
            'status': 'active',
            'reminderEnabled': false,
            'updatedAt': FieldValue.serverTimestamp(),
          }),
        );
      } else {
        await _awaitWrite(
          doc.set({
            'goalId': dailySleepGoalId,
            'goalName': 'Daily Sleep Target',
            'category': 'sleep',
            'metricType': 'sleep_minutes',
            'comparisonType': 'minimum',
            'targetValue': targetMinutes,
            'unit': 'min',
            'frequency': 'daily',
            'startDate': nowDate,
            'status': 'active',
            'reminderEnabled': false,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          }),
        );
      }
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }
}

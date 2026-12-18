import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../core/data/firestore_helpers.dart';
import '../../../core/utils/date_time_utils.dart';
import '../models/water_record.dart';

/// UID-scoped repository contract for M07.5 Water Intake Tracking.
abstract class WaterRepository {
  Stream<List<WaterRecord>> watchWaterRecords(String uid);
  Future<void> createWaterRecord(String uid, WaterRecord record);
  Future<void> updateWaterRecord(String uid, WaterRecord record);
  Future<void> deleteWaterRecord(String uid, String recordId);

  Stream<int?> watchDailyWaterTargetMl(String uid);
  Future<void> saveDailyWaterTargetMl(String uid, int targetMl);
}

class FirestoreWaterRepository implements WaterRepository {
  FirestoreWaterRepository({FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  static const String dailyWaterGoalId = 'goal_daily_water';
  static const Duration _offlineFallbackTimeout = Duration(seconds: 2);

  final FirebaseFirestore? _firestoreOverride;
  bool get _hasFirestore =>
      _firestoreOverride != null || Firebase.apps.isNotEmpty;
  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  void Function(Object error)? onAsyncWriteError;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      FirestoreUserScope.userSubcollection(_firestore, uid, 'water_records');

  DocumentReference<Map<String, dynamic>> _goalDoc(String uid) =>
      FirestoreUserScope.userSubcollection(_firestore, uid, 'fitness_goals')
          .doc(dailyWaterGoalId);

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
  Stream<List<WaterRecord>> watchWaterRecords(String uid) {
    if (!_hasFirestore) return Stream.value(const []);
    return _col(uid)
        .orderBy('recordedAt', descending: true)
        .snapshots(includeMetadataChanges: true)
        .map((snap) => snap.docs.map(WaterRecord.fromFirestore).toList());
  }

  @override
  Future<void> createWaterRecord(String uid, WaterRecord record) async {
    try {
      await _awaitWrite(_col(uid).doc(record.recordId).set(record.toCreateMap()));
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> updateWaterRecord(String uid, WaterRecord record) async {
    try {
      await _awaitWrite(
        _col(uid).doc(record.recordId).update(record.toUpdateMap()),
      );
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> deleteWaterRecord(String uid, String recordId) async {
    try {
      await _awaitWrite(_col(uid).doc(recordId).delete());
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Stream<int?> watchDailyWaterTargetMl(String uid) {
    if (!_hasFirestore) return Stream.value(null);
    return _goalDoc(uid).snapshots(includeMetadataChanges: true).map((snap) {
      if (!snap.exists) return null;
      final data = snap.data();
      if (data == null) return null;
      if (data['status'] != 'active' || data['metricType'] != 'water_ml') {
        return null;
      }
      final raw = data['targetValue'];
      return raw is num && raw > 0 ? raw.toInt() : null;
    });
  }

  @override
  Future<void> saveDailyWaterTargetMl(String uid, int targetMl) async {
    try {
      final docRef = _goalDoc(uid);
      var exists = false;
      try {
        final snap = await docRef.get().timeout(_offlineFallbackTimeout);
        exists = snap.exists;
      } catch (_) {}
      if (exists) {
        await _awaitWrite(
          docRef.update({
            'targetValue': targetMl,
            'status': 'active',
            ...FirestoreUserScope.auditUpdateTimestamp(),
          }),
        );
      } else {
        await _awaitWrite(
          docRef.set({
            'goalId': dailyWaterGoalId,
            'goalName': 'Daily Water Intake',
            'category': 'hydration',
            'metricType': 'water_ml',
            'comparisonType': 'minimum',
            'targetValue': targetMl,
            'unit': 'ml',
            'frequency': 'daily',
            'startDate': FitPulseDateTime.formatLocalDate(DateTime.now()),
            'status': 'active',
            'reminderEnabled': false,
            ...FirestoreUserScope.auditCreateTimestamps(),
          }),
        );
      }
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }
}

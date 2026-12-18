import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../core/data/firestore_helpers.dart';
import '../models/weight_record.dart';

/// UID-scoped repository contract for M07.4 Weight Tracking.
abstract class WeightRepository {
  Stream<List<WeightRecord>> watchWeightRecords(String uid);
  Future<void> createWeightRecord(String uid, WeightRecord record);
  Future<void> updateWeightRecord(String uid, WeightRecord record);
  Future<void> deleteWeightRecord(String uid, String recordId);
}

class FirestoreWeightRepository implements WeightRepository {
  FirestoreWeightRepository({FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;
  bool get _hasFirestore =>
      _firestoreOverride != null || Firebase.apps.isNotEmpty;
  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  void Function(Object error)? onAsyncWriteError;
  static const Duration _offlineFallbackTimeout = Duration(seconds: 2);

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      FirestoreUserScope.userSubcollection(_firestore, uid, 'weight_records');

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
  Stream<List<WeightRecord>> watchWeightRecords(String uid) {
    if (!_hasFirestore) return Stream.value(const []);
    return _col(uid)
        .orderBy('recordedAt', descending: true)
        .snapshots(includeMetadataChanges: true)
        .map((snap) => snap.docs.map(WeightRecord.fromFirestore).toList());
  }

  @override
  Future<void> createWeightRecord(String uid, WeightRecord record) async {
    try {
      await _awaitWrite(_col(uid).doc(record.recordId).set(record.toCreateMap()));
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> updateWeightRecord(String uid, WeightRecord record) async {
    try {
      await _awaitWrite(
        _col(uid).doc(record.recordId).update(record.toUpdateMap()),
      );
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> deleteWeightRecord(String uid, String recordId) async {
    try {
      await _awaitWrite(_col(uid).doc(recordId).delete());
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }
}

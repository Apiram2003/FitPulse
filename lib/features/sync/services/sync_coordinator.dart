import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

enum CacheIsolationStatus {
  cleared,
  skippedNoFirestore,
  failed,
}

/// Coordinates Firestore network/pending-write synchronisation and safe
/// persistent cache isolation on logout / account switch.
abstract class SyncCoordinator {
  Future<bool> syncNow({Duration timeout = const Duration(seconds: 8)});
  Future<CacheIsolationStatus> clearAccountCacheSafely();
}

class FirestoreSyncCoordinator implements SyncCoordinator {
  FirestoreSyncCoordinator({FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  static const bool _useEmulator =
      kDebugMode && bool.fromEnvironment('USE_FIREBASE_EMULATOR');
  static const String _emulatorHost = String.fromEnvironment(
    'FIREBASE_EMULATOR_HOST',
    defaultValue: '10.0.2.2',
  );

  FirebaseFirestore? get _firestore {
    if (_firestoreOverride != null) return _firestoreOverride;
    if (Firebase.apps.isEmpty) return null;
    return FirebaseFirestore.instance;
  }

  @override
  Future<bool> syncNow({Duration timeout = const Duration(seconds: 8)}) async {
    final fs = _firestore;
    if (fs == null) return false;
    await fs.enableNetwork().timeout(timeout);
    await fs.waitForPendingWrites().timeout(timeout);
    return true;
  }

  /// Terminates the active Firestore client (after callers have cancelled all
  /// listeners), clears Firestore's persistent cache, and deletes any
  /// app-internal saved PDF progress reports.
  @override
  Future<CacheIsolationStatus> clearAccountCacheSafely() async {
    await _cleanupInternalReports();
    final fs = _firestore;
    if (fs == null) return CacheIsolationStatus.skippedNoFirestore;
    try {
      await fs.terminate();
      await fs.clearPersistence();
      if (_useEmulator) {
        FirebaseFirestore.instance.useFirestoreEmulator(_emulatorHost, 8080);
      }
      return CacheIsolationStatus.cleared;
    } catch (_) {
      return CacheIsolationStatus.failed;
    }
  }

  Future<void> _cleanupInternalReports() async {
    if (kIsWeb) return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      if (!await dir.exists()) return;
      await for (final entity in dir.list()) {
        if (entity is File &&
            entity.path.contains('fitpulse_progress_report_') &&
            entity.path.endsWith('.pdf')) {
          await entity.delete();
        }
      }
    } catch (_) {
      // Best-effort cleanup of app-internal report files.
    }
  }
}

/// Deterministic in-memory [SyncCoordinator] for unit & widget tests.
class FakeSyncCoordinator implements SyncCoordinator {
  FakeSyncCoordinator({
    this.syncResult = true,
    this.cacheResult = CacheIsolationStatus.cleared,
  });

  bool syncResult;
  CacheIsolationStatus cacheResult;
  int syncCalls = 0;
  int clearCalls = 0;

  @override
  Future<bool> syncNow({Duration timeout = const Duration(seconds: 8)}) async {
    syncCalls++;
    return syncResult;
  }

  @override
  Future<CacheIsolationStatus> clearAccountCacheSafely() async {
    clearCalls++;
    return cacheResult;
  }
}

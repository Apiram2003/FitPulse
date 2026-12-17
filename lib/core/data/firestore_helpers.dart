import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Captures Firestore snapshot cache and pending-write metadata so repositories
/// and ViewModels can distinguish confirmed server state from local/pending data.
class DocumentSyncMetadata {
  const DocumentSyncMetadata({
    required this.hasPendingWrites,
    required this.isFromCache,
  });

  factory DocumentSyncMetadata.fromSnapshot(SnapshotMetadata meta) {
    return DocumentSyncMetadata(
      hasPendingWrites: meta.hasPendingWrites,
      isFromCache: meta.isFromCache,
    );
  }

  final bool hasPendingWrites;
  final bool isFromCache;

  bool get isConfirmedServer => !hasPendingWrites && !isFromCache;
}

/// Safe, user-facing failure type for repository operations.
class RepositoryFailure implements Exception {
  const RepositoryFailure(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'RepositoryFailure($code: $message)';
}

/// Maps Firestore, validation, and asset errors to consistent user-facing messages
/// without leaking internal paths, tokens, or raw exception strings.
abstract final class RepositoryErrorMapper {
  static RepositoryFailure map(Object error) {
    if (error is RepositoryFailure) return error;
    if (error is FormatException) {
      return RepositoryFailure('invalid-input', error.message);
    }
    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          return const RepositoryFailure(
            'permission-denied',
            'You do not have permission to access this data.',
          );
        case 'unauthenticated':
          return const RepositoryFailure(
            'unauthenticated',
            'Please sign in to access personal records.',
          );
        case 'unavailable':
        case 'deadline-exceeded':
          return const RepositoryFailure(
            'unavailable',
            'Service temporarily unavailable. Please try again.',
          );
        case 'not-found':
          return const RepositoryFailure(
            'not-found',
            'The requested record could not be found.',
          );
        default:
          return const RepositoryFailure(
            'firestore-error',
            'Unable to complete this data request. Please try again.',
          );
      }
    }
    return const RepositoryFailure(
      'unknown',
      'Unable to complete this request. Please try again.',
    );
  }
}

/// Reusable UID-scoped Firestore helpers, stable ID generation, and server
/// audit timestamps for personal fitness repositories.
abstract final class FirestoreUserScope {
  static final Random _random = Random.secure();

  static String requireUid(String? uid) {
    final trimmed = uid?.trim() ?? '';
    if (trimmed.isEmpty) {
      throw const RepositoryFailure(
        'unauthenticated',
        'An authenticated account is required.',
      );
    }
    return trimmed;
  }

  static DocumentReference<Map<String, dynamic>> userDoc(
    FirebaseFirestore firestore,
    String uid,
  ) {
    return firestore.collection('users').doc(requireUid(uid));
  }

  static CollectionReference<Map<String, dynamic>> userSubcollection(
    FirebaseFirestore firestore,
    String uid,
    String subcollection,
  ) {
    return userDoc(firestore, uid).collection(subcollection);
  }

  /// Generates a collision-resistant, URL-safe stable document identifier
  /// (`{prefix}_{timestampMs}_{randomHex}`) for idempotent retries.
  static String generateStableId(String prefix) {
    final cleanPrefix = prefix.trim().isEmpty ? 'rec' : prefix.trim();
    final ts = DateTime.now().toUtc().millisecondsSinceEpoch;
    final rand = _random.nextInt(0x7fffffff).toRadixString(16).padLeft(8, '0');
    return '${cleanPrefix}_${ts}_$rand';
  }

  static Map<String, Object?> auditCreateTimestamps() => {
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  };

  static Map<String, Object?> auditUpdateTimestamp() => {
    'updatedAt': FieldValue.serverTimestamp(),
  };
}

/// Tracks active stream subscriptions for safe disposal on logout or account switch.
class SubscriptionBag {
  final List<StreamSubscription<dynamic>> _subscriptions = [];

  void add(StreamSubscription<dynamic> subscription) {
    _subscriptions.add(subscription);
  }

  Future<void> clear() async {
    final copy = List<StreamSubscription<dynamic>>.from(_subscriptions);
    _subscriptions.clear();
    for (final sub in copy) {
      await sub.cancel();
    }
  }
}

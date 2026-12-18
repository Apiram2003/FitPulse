import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_profile.dart';

class ProfileFailure implements Exception {
  const ProfileFailure(this.message, {this.isPermissionDenied = false});
  final String message;
  final bool isPermissionDenied;

  @override
  String toString() => 'ProfileFailure($message)';
}

abstract interface class ProfileRepository {
  Future<UserProfile?> fetchProfile(String uid);

  Future<UserProfile> completeOnboarding({
    required UserProfile profile,
    required double weightKg,
    required DateTime recordedAt,
  });

  Future<void> updateHeightCm(String uid, double heightCm);

  Future<UserProfile> updateProfile(UserProfile profile);
}

class FirestoreProfileRepository implements ProfileRepository {
  FirestoreProfileRepository({FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;
  FirebaseFirestore get _db => _firestoreOverride ?? FirebaseFirestore.instance;

  @override
  Future<UserProfile?> fetchProfile(String uid) async {
    try {
      DocumentSnapshot<Map<String, dynamic>> snap;
      try {
        snap = await _db
            .collection('users')
            .doc(uid)
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 4));
      } on TimeoutException {
        snap = await _db
            .collection('users')
            .doc(uid)
            .get(const GetOptions(source: Source.cache));
      } on FirebaseException catch (e) {
        if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
          snap = await _db
              .collection('users')
              .doc(uid)
              .get(const GetOptions(source: Source.cache));
        } else {
          rethrow;
        }
      }
      if (snap.metadata.hasPendingWrites) {
        throw const ProfileFailure(
          'Profile changes are still syncing. Please retry.',
        );
      }
      if (!snap.exists) return null;
      final profile = UserProfile.fromMap(snap.data());
      if (profile == null) {
        throw const ProfileFailure(
          'Your profile record is incomplete or unreadable.',
        );
      }
      if (snap.metadata.isFromCache && !profile.profileCompleted) {
        throw const ProfileFailure(
          'An internet connection is required to verify profile setup.',
        );
      }
      return profile;
    } on ProfileFailure {
      rethrow;
    } on FirebaseException catch (e) {
      throw ProfileFailure(
        _mapFirestoreError(e.code),
        isPermissionDenied: e.code == 'permission-denied',
      );
    } catch (_) {
      throw const ProfileFailure('Unable to load your profile right now.');
    }
  }

  @override
  Future<UserProfile> completeOnboarding({
    required UserProfile profile,
    required double weightKg,
    required DateTime recordedAt,
  }) async {
    final userRef = _db.collection('users').doc(profile.uid);
    final weightId = ProfileContracts.initialWeightRecordId(profile.uid);
    final weightRef = userRef.collection('weight_records').doc(weightId);

    try {
      final existingSnap = await userRef.get();
      if (existingSnap.exists) {
        final existing = UserProfile.fromMap(existingSnap.data());
        if (existing != null && existing.profileCompleted) {
          // Never overwrite an already-completed profile or initial weight.
          return existing;
        }
      }

      final batch = _db.batch();
      final commonProfileFields = <String, dynamic>{
        'uid': profile.uid,
        'fullName': profile.fullName.trim(),
        'email': profile.email,
        'dateOfBirth': profile.dateOfBirth,
        'gender': profile.gender,
        'heightCm': profile.heightCm,
        'profilePhotoPath': null,
        'fitnessObjective': profile.fitnessObjective,
        'experienceLevel': profile.experienceLevel,
        'activityLevel': profile.activityLevel,
        'workoutLocation': profile.workoutLocation,
        'preferredWorkoutDays': profile.preferredWorkoutDays,
        'preferredWorkoutTime': profile.preferredWorkoutTime,
        'profileCompleted': true,
        'termsVersion': ProfileContracts.termsVersion,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (!existingSnap.exists) {
        batch.set(userRef, {
          ...commonProfileFields,
          'termsAcceptedAt': FieldValue.serverTimestamp(),
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        batch.update(userRef, commonProfileFields);
      }

      batch.set(weightRef, {
        'recordId': weightId,
        'weightKg': weightKg,
        'heightCmSnapshot': profile.heightCm,
        'recordedAt': Timestamp.fromDate(recordedAt),
        'recordDate': ProfileContracts.formatLocalDate(recordedAt),
        'notes': null,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();

      return UserProfile(
        uid: profile.uid,
        fullName: profile.fullName.trim(),
        email: profile.email,
        dateOfBirth: profile.dateOfBirth,
        gender: profile.gender,
        heightCm: profile.heightCm,
        fitnessObjective: profile.fitnessObjective,
        experienceLevel: profile.experienceLevel,
        activityLevel: profile.activityLevel,
        workoutLocation: profile.workoutLocation,
        preferredWorkoutDays: profile.preferredWorkoutDays,
        preferredWorkoutTime: profile.preferredWorkoutTime,
        profileCompleted: true,
        termsVersion: ProfileContracts.termsVersion,
      );
    } on ProfileFailure {
      rethrow;
    } on FirebaseException catch (e) {
      throw ProfileFailure(
        _mapFirestoreError(e.code),
        isPermissionDenied: e.code == 'permission-denied',
      );
    } catch (_) {
      throw const ProfileFailure('Unable to save your profile right now.');
    }
  }

  @override
  Future<void> updateHeightCm(String uid, double heightCm) async {
    try {
      await _db.collection('users').doc(uid).update({
        'heightCm': heightCm,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw ProfileFailure(
        _mapFirestoreError(e.code),
        isPermissionDenied: e.code == 'permission-denied',
      );
    } catch (_) {
      throw const ProfileFailure('Unable to update height right now.');
    }
  }

  @override
  Future<UserProfile> updateProfile(UserProfile profile) async {
    try {
      await _db.collection('users').doc(profile.uid).update({
        'fullName': profile.fullName.trim(),
        'dateOfBirth': profile.dateOfBirth,
        'gender': profile.gender,
        'heightCm': profile.heightCm,
        'fitnessObjective': profile.fitnessObjective,
        'experienceLevel': profile.experienceLevel,
        'activityLevel': profile.activityLevel,
        'workoutLocation': profile.workoutLocation,
        'preferredWorkoutDays': profile.preferredWorkoutDays,
        'preferredWorkoutTime': profile.preferredWorkoutTime,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return profile;
    } on FirebaseException catch (e) {
      throw ProfileFailure(
        _mapFirestoreError(e.code),
        isPermissionDenied: e.code == 'permission-denied',
      );
    } catch (_) {
      throw const ProfileFailure('Unable to save your profile right now.');
    }
  }

  static String _mapFirestoreError(String code) {
    switch (code) {
      case 'unavailable':
      case 'deadline-exceeded':
        return 'Network unavailable. Check your connection and try again.';
      case 'permission-denied':
      case 'unauthenticated':
        return 'Verification or session expired. Please sign in again.';
      default:
        return 'Unable to save your profile right now. Please try again.';
    }
  }
}

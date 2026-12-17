import 'package:flutter/material.dart';

abstract final class ProfileContracts {
  static const termsVersion = '1.0';

  static const genderOptions = <String, String>{
    'woman': 'Woman',
    'man': 'Man',
    'non_binary': 'Non-binary',
    'prefer_not_to_say': 'Prefer not to say',
  };

  static const objectiveOptions = <String, String>{
    'general_fitness': 'General fitness',
    'build_strength': 'Build strength',
    'improve_endurance': 'Improve endurance',
    'manage_weight': 'Manage weight',
    'other': 'Other',
  };

  static const experienceOptions = <String, String>{
    'beginner': 'Beginner',
    'intermediate': 'Intermediate',
    'advanced': 'Advanced',
  };

  static const activityOptions = <String, String>{
    'low': 'Low',
    'moderate': 'Moderate',
    'high': 'High',
  };

  static const locationOptions = <String, String>{
    'home': 'Home',
    'gym': 'Gym',
    'outdoors': 'Outdoors',
    'no_preference': 'No preference',
  };

  static const weekdayOptions = <String, String>{
    'mon': 'Mon',
    'tue': 'Tue',
    'wed': 'Wed',
    'thu': 'Thu',
    'fri': 'Fri',
    'sat': 'Sat',
    'sun': 'Sun',
  };

  static String initialWeightRecordId(String uid) => 'initial_$uid';

  static String formatLocalDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String formatTime24h(TimeOfDay time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.dateOfBirth,
    this.gender,
    required this.heightCm,
    required this.fitnessObjective,
    required this.experienceLevel,
    required this.activityLevel,
    required this.workoutLocation,
    required this.preferredWorkoutDays,
    this.preferredWorkoutTime,
    required this.profileCompleted,
    required this.termsVersion,
  });

  final String uid;
  final String fullName;
  final String email;
  final String? dateOfBirth;
  final String? gender;
  final double? heightCm;
  final String? fitnessObjective;
  final String? experienceLevel;
  final String? activityLevel;
  final String? workoutLocation;
  final List<String> preferredWorkoutDays;
  final String? preferredWorkoutTime;
  final bool profileCompleted;
  final String termsVersion;

  static UserProfile? fromMap(Map<String, dynamic>? map) {
    if (map == null) return null;
    final uid = map['uid'];
    final fullName = map['fullName'];
    final email = map['email'];
    final completed = map['profileCompleted'];
    final termsVersion = map['termsVersion'];
    if (uid is! String ||
        fullName is! String ||
        email is! String ||
        completed is! bool ||
        termsVersion is! String) {
      return null;
    }
    final rawHeight = map['heightCm'];
    final rawDays = map['preferredWorkoutDays'];
    return UserProfile(
      uid: uid,
      fullName: fullName,
      email: email,
      dateOfBirth: map['dateOfBirth'] as String?,
      gender: map['gender'] as String?,
      heightCm: rawHeight is num ? rawHeight.toDouble() : null,
      fitnessObjective: map['fitnessObjective'] as String?,
      experienceLevel: map['experienceLevel'] as String?,
      activityLevel: map['activityLevel'] as String?,
      workoutLocation: map['workoutLocation'] as String?,
      preferredWorkoutDays: rawDays is List
          ? rawDays.whereType<String>().toList()
          : const [],
      preferredWorkoutTime: map['preferredWorkoutTime'] as String?,
      profileCompleted: completed,
      termsVersion: termsVersion,
    );
  }
}

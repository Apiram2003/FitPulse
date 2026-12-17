import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/firestore_helpers.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/value_validators.dart';
import 'exercise_item.dart';

/// Snapshot of an exercise inside a user's `workout_plans/{planId}` document.
class WorkoutPlanExercise {
  const WorkoutPlanExercise({
    required this.exerciseId,
    required this.name,
    required this.trackingType,
    this.targetSets,
    this.targetReps,
    this.targetWeightKg,
    this.targetDurationSeconds,
    this.targetDistanceMeters,
    this.restSeconds,
  });

  factory WorkoutPlanExercise.validated({
    required String exerciseId,
    required String name,
    required String trackingType,
    int? targetSets,
    int? targetReps,
    double? targetWeightKg,
    int? targetDurationSeconds,
    double? targetDistanceMeters,
    int? restSeconds,
  }) {
    final cleanType = ValueValidators.requireNonEmptyText(
      trackingType,
      maxLength: 32,
      label: 'Tracking type',
    );
    if (!ExerciseItem.allowedTrackingTypes.contains(cleanType)) {
      throw FormatException('Unsupported trackingType: $cleanType');
    }
    final cleanName = ValueValidators.requireNonEmptyText(
      name,
      maxLength: 120,
      label: 'Exercise name',
    );
    final cleanId = ValueValidators.requireNonEmptyText(
      exerciseId,
      maxLength: 120,
      label: 'Exercise ID',
    );
    final cleanRest = restSeconds == null
        ? null
        : ValueValidators.requireNonNegativeInt(
            restSeconds,
            label: 'Rest seconds',
          );

    if (cleanType == 'strength' || cleanType == 'bodyweight') {
      final sets = ValueValidators.requirePositiveInt(
        targetSets,
        label: '$cleanName target sets',
      );
      final reps = ValueValidators.requirePositiveInt(
        targetReps,
        label: '$cleanName target reps',
      );
      final weight = cleanType == 'strength'
          ? ValueValidators.optionalNonNegativeFinite(
              targetWeightKg,
              label: '$cleanName target weight (kg)',
            )
          : null;
      return WorkoutPlanExercise(
        exerciseId: cleanId,
        name: cleanName,
        trackingType: cleanType,
        targetSets: sets,
        targetReps: reps,
        targetWeightKg: weight,
        restSeconds: cleanRest,
      );
    }
    if (cleanType == 'time_based') {
      final sets = targetSets == null
          ? 1
          : ValueValidators.requirePositiveInt(
              targetSets,
              label: '$cleanName target sets',
            );
      final duration = ValueValidators.requirePositiveInt(
        targetDurationSeconds,
        label: '$cleanName target duration (s)',
      );
      return WorkoutPlanExercise(
        exerciseId: cleanId,
        name: cleanName,
        trackingType: cleanType,
        targetSets: sets,
        targetDurationSeconds: duration,
        restSeconds: cleanRest,
      );
    }
    // cardio
    final duration = targetDurationSeconds == null
        ? null
        : ValueValidators.requirePositiveInt(
            targetDurationSeconds,
            label: '$cleanName target duration (s)',
          );
    final distance = ValueValidators.optionalNonNegativeFinite(
      targetDistanceMeters,
      label: '$cleanName target distance (m)',
    );
    if (duration == null && (distance == null || distance <= 0)) {
      throw FormatException(
        '$cleanName requires a positive duration or distance target.',
      );
    }
    return WorkoutPlanExercise(
      exerciseId: cleanId,
      name: cleanName,
      trackingType: cleanType,
      targetDurationSeconds: duration,
      targetDistanceMeters: distance,
      restSeconds: cleanRest,
    );
  }

  factory WorkoutPlanExercise.fromMap(Map<String, dynamic> map) {
    return WorkoutPlanExercise.validated(
      exerciseId: (map['exerciseId'] as String?) ?? '',
      name: (map['name'] as String?) ?? '',
      trackingType: (map['trackingType'] as String?) ?? 'strength',
      targetSets: (map['targetSets'] as num?)?.toInt(),
      targetReps: (map['targetReps'] as num?)?.toInt(),
      targetWeightKg: (map['targetWeightKg'] as num?)?.toDouble(),
      targetDurationSeconds: (map['targetDurationSeconds'] as num?)?.toInt(),
      targetDistanceMeters: (map['targetDistanceMeters'] as num?)?.toDouble(),
      restSeconds: (map['restSeconds'] as num?)?.toInt(),
    );
  }

  factory WorkoutPlanExercise.fromTemplateExercise(WorkoutTemplateExercise ex) {
    return WorkoutPlanExercise.validated(
      exerciseId: ex.exerciseId,
      name: ex.name,
      trackingType: ex.trackingType,
      targetSets: ex.targetSets,
      targetReps: ex.targetReps,
      targetWeightKg: ex.targetWeightKg,
      targetDurationSeconds: ex.targetDurationSeconds,
      targetDistanceMeters: ex.targetDistanceMeters,
      restSeconds: ex.restSeconds,
    );
  }

  final String exerciseId;
  final String name;
  final String trackingType;
  final int? targetSets;
  final int? targetReps;
  final double? targetWeightKg;
  final int? targetDurationSeconds;
  final double? targetDistanceMeters;
  final int? restSeconds;

  Map<String, Object?> toMap() => {
    'exerciseId': exerciseId,
    'name': name,
    'trackingType': trackingType,
    if (targetSets != null) 'targetSets': targetSets,
    if (targetReps != null) 'targetReps': targetReps,
    if (targetWeightKg != null) 'targetWeightKg': targetWeightKg,
    if (targetDurationSeconds != null)
      'targetDurationSeconds': targetDurationSeconds,
    if (targetDistanceMeters != null)
      'targetDistanceMeters': targetDistanceMeters,
    if (restSeconds != null) 'restSeconds': restSeconds,
  };
}

/// User-owned workout plan stored at `users/{uid}/workout_plans/{planId}`.
class WorkoutPlan {
  const WorkoutPlan({
    required this.planId,
    required this.workoutName,
    required this.scheduledDate,
    required this.location,
    required this.difficulty,
    required this.estimatedDurationMinutes,
    required this.exercises,
    this.notes,
    required this.status,
    this.sourceTemplateId,
    this.createdAt,
    this.updatedAt,
    this.syncMetadata,
  });

  static const Set<String> allowedStatuses = {
    'scheduled',
    'completed',
    'skipped',
    'cancelled',
  };

  factory WorkoutPlan.validated({
    required String planId,
    required String workoutName,
    required String scheduledDate,
    required String location,
    required String difficulty,
    required int estimatedDurationMinutes,
    required List<WorkoutPlanExercise> exercises,
    String? notes,
    String status = 'scheduled',
    String? sourceTemplateId,
    DateTime? createdAt,
    DateTime? updatedAt,
    DocumentSyncMetadata? syncMetadata,
  }) {
    final cleanDate = scheduledDate.trim();
    if (FitPulseDateTime.tryParseLocalDate(cleanDate) == null) {
      throw const FormatException('Scheduled date must use YYYY-MM-DD.');
    }
    if (!WorkoutTemplate.allowedLocations.contains(location)) {
      throw FormatException('Unsupported location: $location');
    }
    if (!ExerciseItem.allowedDifficulties.contains(difficulty)) {
      throw FormatException('Unsupported difficulty: $difficulty');
    }
    if (!allowedStatuses.contains(status)) {
      throw FormatException('Unsupported workout plan status: $status');
    }
    if (exercises.isEmpty || exercises.length > 50) {
      throw const FormatException(
        'Workout plan must include between 1 and 50 exercises.',
      );
    }
    return WorkoutPlan(
      planId: ValueValidators.requireNonEmptyText(planId, label: 'Plan ID'),
      workoutName: ValueValidators.requireNonEmptyText(
        workoutName,
        maxLength: 120,
        label: 'Workout name',
      ),
      scheduledDate: cleanDate,
      location: location,
      difficulty: difficulty,
      estimatedDurationMinutes: ValueValidators.requirePositiveInt(
        estimatedDurationMinutes,
        label: 'Estimated duration (min)',
      ),
      exercises: List.unmodifiable(exercises),
      notes: ValueValidators.optionalText(
        notes,
        maxLength: 1000,
        label: 'Notes',
      ),
      status: status,
      sourceTemplateId: ValueValidators.optionalText(
        sourceTemplateId,
        maxLength: 120,
        label: 'Source template ID',
      ),
      createdAt: createdAt,
      updatedAt: updatedAt,
      syncMetadata: syncMetadata,
    );
  }

  factory WorkoutPlan.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawExercises = (data['exercises'] as List<dynamic>? ?? [])
        .map((e) => WorkoutPlanExercise.fromMap(e as Map<String, dynamic>))
        .toList();
    return WorkoutPlan.validated(
      planId: (data['planId'] as String?) ?? doc.id,
      workoutName: (data['workoutName'] as String?) ?? '',
      scheduledDate: (data['scheduledDate'] as String?) ?? '',
      location: (data['location'] as String?) ?? 'home',
      difficulty: (data['difficulty'] as String?) ?? 'beginner',
      estimatedDurationMinutes:
          (data['estimatedDurationMinutes'] as num?)?.toInt() ?? 30,
      exercises: rawExercises,
      notes: data['notes'] as String?,
      status: (data['status'] as String?) ?? 'scheduled',
      sourceTemplateId: data['sourceTemplateId'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      syncMetadata: DocumentSyncMetadata.fromSnapshot(doc.metadata),
    );
  }

  factory WorkoutPlan.fromTemplate({
    required WorkoutTemplate template,
    required String planId,
    required String scheduledDate,
  }) {
    return WorkoutPlan.validated(
      planId: planId,
      workoutName: template.workoutName,
      scheduledDate: scheduledDate,
      location: template.location,
      difficulty: template.difficulty,
      estimatedDurationMinutes: template.estimatedDurationMinutes,
      exercises: template.exercises
          .map(WorkoutPlanExercise.fromTemplateExercise)
          .toList(),
      notes: template.notes,
      status: 'scheduled',
      sourceTemplateId: template.templateId,
    );
  }

  final String planId;
  final String workoutName;
  final String scheduledDate;
  final String location;
  final String difficulty;
  final int estimatedDurationMinutes;
  final List<WorkoutPlanExercise> exercises;
  final String? notes;
  final String status;
  final String? sourceTemplateId;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DocumentSyncMetadata? syncMetadata;

  WorkoutPlan copyWith({
    String? planId,
    String? workoutName,
    String? scheduledDate,
    String? location,
    String? difficulty,
    int? estimatedDurationMinutes,
    List<WorkoutPlanExercise>? exercises,
    String? notes,
    String? status,
    String? sourceTemplateId,
  }) {
    return WorkoutPlan.validated(
      planId: planId ?? this.planId,
      workoutName: workoutName ?? this.workoutName,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      location: location ?? this.location,
      difficulty: difficulty ?? this.difficulty,
      estimatedDurationMinutes:
          estimatedDurationMinutes ?? this.estimatedDurationMinutes,
      exercises: exercises ?? this.exercises,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      sourceTemplateId: sourceTemplateId ?? this.sourceTemplateId,
      createdAt: createdAt,
      updatedAt: updatedAt,
      syncMetadata: syncMetadata,
    );
  }

  Map<String, Object?> toCreateMap() => {
    'planId': planId,
    'workoutName': workoutName,
    'scheduledDate': scheduledDate,
    'location': location,
    'difficulty': difficulty,
    'estimatedDurationMinutes': estimatedDurationMinutes,
    'exercises': exercises.map((e) => e.toMap()).toList(),
    'notes': notes,
    'status': status,
    'sourceTemplateId': sourceTemplateId,
    ...FirestoreUserScope.auditCreateTimestamps(),
  };

  Map<String, Object?> toUpdateMap() => {
    'workoutName': workoutName,
    'scheduledDate': scheduledDate,
    'location': location,
    'difficulty': difficulty,
    'estimatedDurationMinutes': estimatedDurationMinutes,
    'exercises': exercises.map((e) => e.toMap()).toList(),
    'notes': notes,
    'status': status,
    'sourceTemplateId': sourceTemplateId,
    ...FirestoreUserScope.auditUpdateTimestamp(),
  };
}

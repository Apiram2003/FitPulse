import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/firestore_helpers.dart';
import '../../../core/utils/value_validators.dart';
import 'exercise_item.dart';
import 'workout_plan.dart';

/// Actual set performance recorded during a workout session.
class WorkoutSetRecord {
  const WorkoutSetRecord({
    required this.setNumber,
    this.reps,
    this.weightKg,
    this.durationSeconds,
    this.completed = false,
  });

  factory WorkoutSetRecord.fromMap(Map<String, dynamic> map) {
    return WorkoutSetRecord(
      setNumber: ValueValidators.requirePositiveInt(
        (map['setNumber'] as num?)?.toInt(),
        label: 'setNumber',
      ),
      reps: (map['reps'] as num?)?.toInt(),
      weightKg: (map['weightKg'] as num?)?.toDouble(),
      durationSeconds: (map['durationSeconds'] as num?)?.toInt(),
      completed: map['completed'] == true,
    );
  }

  final int setNumber;
  final int? reps;
  final double? weightKg;
  final int? durationSeconds;
  final bool completed;

  WorkoutSetRecord copyWith({
    int? reps,
    double? weightKg,
    int? durationSeconds,
    bool? completed,
  }) {
    return WorkoutSetRecord(
      setNumber: setNumber,
      reps: reps ?? this.reps,
      weightKg: weightKg ?? this.weightKg,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      completed: completed ?? this.completed,
    );
  }

  Map<String, Object?> toMap() => {
    'setNumber': setNumber,
    if (reps != null) 'reps': reps,
    if (weightKg != null) 'weightKg': weightKg,
    if (durationSeconds != null) 'durationSeconds': durationSeconds,
    'completed': completed,
  };
}

/// Snapshot of an exercise and its recorded performance inside `workout_sessions/{sessionId}`.
class WorkoutExerciseRecord {
  const WorkoutExerciseRecord({
    required this.exerciseId,
    required this.name,
    required this.trackingType,
    this.setRecords = const [],
    this.actualDurationSeconds,
    this.actualDistanceMeters,
    this.restSeconds,
    this.completed = false,
  });

  factory WorkoutExerciseRecord.fromPlanExercise(WorkoutPlanExercise ex) {
    final sets = <WorkoutSetRecord>[];
    if (ex.trackingType == 'strength' ||
        ex.trackingType == 'bodyweight' ||
        ex.trackingType == 'time_based') {
      final count = ex.targetSets ?? 1;
      for (var i = 1; i <= count; i++) {
        sets.add(
          WorkoutSetRecord(
            setNumber: i,
            reps: ex.targetReps,
            weightKg: ex.targetWeightKg,
            durationSeconds: ex.targetDurationSeconds,
          ),
        );
      }
    }
    return WorkoutExerciseRecord(
      exerciseId: ex.exerciseId,
      name: ex.name,
      trackingType: ex.trackingType,
      setRecords: sets,
      actualDurationSeconds: ex.targetDurationSeconds,
      actualDistanceMeters: ex.targetDistanceMeters,
      restSeconds: ex.restSeconds,
    );
  }

  factory WorkoutExerciseRecord.fromMap(Map<String, dynamic> map) {
    final trackingType = ValueValidators.requireNonEmptyText(
      map['trackingType'] as String?,
      maxLength: 32,
      label: 'trackingType',
    );
    if (!ExerciseItem.allowedTrackingTypes.contains(trackingType)) {
      throw FormatException('Unsupported trackingType: $trackingType');
    }
    final sets = (map['setRecords'] as List<dynamic>? ?? [])
        .map((e) => WorkoutSetRecord.fromMap(e as Map<String, dynamic>))
        .toList();
    return WorkoutExerciseRecord(
      exerciseId: ValueValidators.requireNonEmptyText(
        map['exerciseId'] as String?,
        label: 'exerciseId',
      ),
      name: ValueValidators.requireNonEmptyText(
        map['name'] as String?,
        label: 'name',
      ),
      trackingType: trackingType,
      setRecords: List.unmodifiable(sets),
      actualDurationSeconds: (map['actualDurationSeconds'] as num?)?.toInt(),
      actualDistanceMeters: (map['actualDistanceMeters'] as num?)?.toDouble(),
      restSeconds: (map['restSeconds'] as num?)?.toInt(),
      completed: map['completed'] == true,
    );
  }

  final String exerciseId;
  final String name;
  final String trackingType;
  final List<WorkoutSetRecord> setRecords;
  final int? actualDurationSeconds;
  final double? actualDistanceMeters;
  final int? restSeconds;
  final bool completed;

  WorkoutExerciseRecord copyWith({
    List<WorkoutSetRecord>? setRecords,
    int? actualDurationSeconds,
    double? actualDistanceMeters,
    bool? completed,
  }) {
    return WorkoutExerciseRecord(
      exerciseId: exerciseId,
      name: name,
      trackingType: trackingType,
      setRecords: setRecords ?? this.setRecords,
      actualDurationSeconds:
          actualDurationSeconds ?? this.actualDurationSeconds,
      actualDistanceMeters: actualDistanceMeters ?? this.actualDistanceMeters,
      restSeconds: restSeconds,
      completed: completed ?? this.completed,
    );
  }

  Map<String, Object?> toMap() => {
    'exerciseId': exerciseId,
    'name': name,
    'trackingType': trackingType,
    if (setRecords.isNotEmpty)
      'setRecords': setRecords.map((s) => s.toMap()).toList(),
    if (actualDurationSeconds != null)
      'actualDurationSeconds': actualDurationSeconds,
    if (actualDistanceMeters != null)
      'actualDistanceMeters': actualDistanceMeters,
    if (restSeconds != null) 'restSeconds': restSeconds,
    'completed': completed,
  };
}

/// User-owned workout session stored at `users/{uid}/workout_sessions/{sessionId}`.
class WorkoutSession {
  const WorkoutSession({
    required this.sessionId,
    this.planId,
    required this.workoutName,
    required this.startedAt,
    this.completedAt,
    required this.durationSeconds,
    required this.exerciseRecords,
    required this.totalExercises,
    required this.completedExercises,
    required this.status,
    this.notes,
    this.createdAt,
    this.updatedAt,
    this.syncMetadata,
  });

  static const Set<String> allowedStatuses = {
    'in_progress',
    'completed',
    'partially_completed',
    'skipped',
    'cancelled',
  };

  factory WorkoutSession.validated({
    required String sessionId,
    String? planId,
    required String workoutName,
    required DateTime startedAt,
    DateTime? completedAt,
    required int durationSeconds,
    required List<WorkoutExerciseRecord> exerciseRecords,
    required int totalExercises,
    required int completedExercises,
    required String status,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    DocumentSyncMetadata? syncMetadata,
  }) {
    if (!allowedStatuses.contains(status)) {
      throw FormatException('Unsupported session status: $status');
    }
    if (exerciseRecords.length > 50) {
      throw const FormatException('Maximum 50 exercise records per session.');
    }
    final cleanDuration = ValueValidators.requireNonNegativeInt(
      durationSeconds,
      label: 'durationSeconds',
    );
    final cleanTotal = ValueValidators.requireNonNegativeInt(
      totalExercises,
      label: 'totalExercises',
    );
    final cleanCompleted = ValueValidators.requireNonNegativeInt(
      completedExercises,
      label: 'completedExercises',
    );
    if (cleanCompleted > cleanTotal) {
      throw const FormatException(
        'Completed exercises cannot exceed total exercises.',
      );
    }
    if (completedAt != null && completedAt.isBefore(startedAt)) {
      throw const FormatException(
        'Completion time cannot be earlier than start time.',
      );
    }
    return WorkoutSession(
      sessionId: ValueValidators.requireNonEmptyText(
        sessionId,
        label: 'Session ID',
      ),
      planId: ValueValidators.optionalText(
        planId,
        maxLength: 120,
        label: 'Plan ID',
      ),
      workoutName: ValueValidators.requireNonEmptyText(
        workoutName,
        maxLength: 120,
        label: 'Workout name',
      ),
      startedAt: startedAt,
      completedAt: completedAt,
      durationSeconds: cleanDuration,
      exerciseRecords: List.unmodifiable(exerciseRecords),
      totalExercises: cleanTotal,
      completedExercises: cleanCompleted,
      status: status,
      notes: ValueValidators.optionalText(
        notes,
        maxLength: 1000,
        label: 'Notes',
      ),
      createdAt: createdAt,
      updatedAt: updatedAt,
      syncMetadata: syncMetadata,
    );
  }

  factory WorkoutSession.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final records = (data['exerciseRecords'] as List<dynamic>? ?? [])
        .map((e) => WorkoutExerciseRecord.fromMap(e as Map<String, dynamic>))
        .toList();
    return WorkoutSession.validated(
      sessionId: (data['sessionId'] as String?) ?? doc.id,
      planId: data['planId'] as String?,
      workoutName: (data['workoutName'] as String?) ?? '',
      startedAt: (data['startedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      completedAt: (data['completedAt'] as Timestamp?)?.toDate(),
      durationSeconds: (data['durationSeconds'] as num?)?.toInt() ?? 0,
      exerciseRecords: records,
      totalExercises:
          (data['totalExercises'] as num?)?.toInt() ?? records.length,
      completedExercises: (data['completedExercises'] as num?)?.toInt() ?? 0,
      status: (data['status'] as String?) ?? 'in_progress',
      notes: data['notes'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      syncMetadata: DocumentSyncMetadata.fromSnapshot(doc.metadata),
    );
  }

  final String sessionId;
  final String? planId;
  final String workoutName;
  final DateTime startedAt;
  final DateTime? completedAt;
  final int durationSeconds;
  final List<WorkoutExerciseRecord> exerciseRecords;
  final int totalExercises;
  final int completedExercises;
  final String status;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DocumentSyncMetadata? syncMetadata;

  WorkoutSession copyWith({
    String? workoutName,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    int? durationSeconds,
    List<WorkoutExerciseRecord>? exerciseRecords,
    int? totalExercises,
    int? completedExercises,
    String? status,
    String? notes,
  }) {
    return WorkoutSession.validated(
      sessionId: sessionId,
      planId: planId,
      workoutName: workoutName ?? this.workoutName,
      startedAt: startedAt,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      durationSeconds: durationSeconds ?? this.durationSeconds,
      exerciseRecords: exerciseRecords ?? this.exerciseRecords,
      totalExercises: totalExercises ?? this.totalExercises,
      completedExercises: completedExercises ?? this.completedExercises,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt,
      syncMetadata: syncMetadata,
    );
  }

  Map<String, Object?> toCreateMap() => {
    'sessionId': sessionId,
    'planId': planId,
    'workoutName': workoutName,
    'startedAt': Timestamp.fromDate(startedAt.toUtc()),
    'completedAt': completedAt == null
        ? null
        : Timestamp.fromDate(completedAt!.toUtc()),
    'durationSeconds': durationSeconds,
    'exerciseRecords': exerciseRecords.map((e) => e.toMap()).toList(),
    'totalExercises': totalExercises,
    'completedExercises': completedExercises,
    'status': status,
    'notes': notes,
    ...FirestoreUserScope.auditCreateTimestamps(),
  };

  Map<String, Object?> toUpdateMap() => {
    'planId': planId,
    'workoutName': workoutName,
    'startedAt': Timestamp.fromDate(startedAt.toUtc()),
    'completedAt': completedAt == null
        ? null
        : Timestamp.fromDate(completedAt!.toUtc()),
    'durationSeconds': durationSeconds,
    'exerciseRecords': exerciseRecords.map((e) => e.toMap()).toList(),
    'totalExercises': totalExercises,
    'completedExercises': completedExercises,
    'status': status,
    'notes': notes,
    ...FirestoreUserScope.auditUpdateTimestamp(),
  };
}

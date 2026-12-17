import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/firestore_helpers.dart';
import '../../../core/utils/value_validators.dart';
import 'exercise_item.dart';

/// User-owned custom exercise stored at `users/{uid}/custom_exercises/{exerciseId}`.
class CustomExercise {
  const CustomExercise({
    required this.exerciseId,
    required this.name,
    required this.muscleGroup,
    required this.trackingType,
    this.equipment,
    required this.difficulty,
    this.description,
    this.notes,
    this.createdAt,
    this.updatedAt,
    this.syncMetadata,
  });

  factory CustomExercise.validated({
    required String exerciseId,
    required String name,
    required String muscleGroup,
    required String trackingType,
    String? equipment,
    required String difficulty,
    String? description,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    DocumentSyncMetadata? syncMetadata,
  }) {
    final cleanId = ValueValidators.requireNonEmptyText(
      exerciseId,
      label: 'Exercise ID',
    );
    final cleanType = ValueValidators.requireNonEmptyText(
      trackingType,
      maxLength: 32,
      label: 'Tracking type',
    );
    if (!ExerciseItem.allowedTrackingTypes.contains(cleanType)) {
      throw FormatException('Unsupported tracking type: $cleanType');
    }
    final cleanDifficulty = ValueValidators.requireNonEmptyText(
      difficulty,
      maxLength: 32,
      label: 'Difficulty',
    );
    if (!ExerciseItem.allowedDifficulties.contains(cleanDifficulty)) {
      throw FormatException('Unsupported difficulty: $cleanDifficulty');
    }
    return CustomExercise(
      exerciseId: cleanId,
      name: ValueValidators.requireNonEmptyText(
        name,
        maxLength: 120,
        label: 'Exercise name',
      ),
      muscleGroup: ValueValidators.requireNonEmptyText(
        muscleGroup,
        maxLength: 80,
        label: 'Muscle group',
      ),
      trackingType: cleanType,
      equipment: ValueValidators.optionalText(
        equipment,
        maxLength: 80,
        label: 'Equipment',
      ),
      difficulty: cleanDifficulty,
      description: ValueValidators.optionalText(
        description,
        maxLength: 1000,
        label: 'Description',
      ),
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

  factory CustomExercise.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return CustomExercise.validated(
      exerciseId: (data['exerciseId'] as String?) ?? doc.id,
      name: (data['name'] as String?) ?? '',
      muscleGroup: (data['muscleGroup'] as String?) ?? '',
      trackingType: (data['trackingType'] as String?) ?? 'strength',
      equipment: data['equipment'] as String?,
      difficulty: (data['difficulty'] as String?) ?? 'beginner',
      description: data['description'] as String?,
      notes: data['notes'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      syncMetadata: DocumentSyncMetadata.fromSnapshot(doc.metadata),
    );
  }

  final String exerciseId;
  final String name;
  final String muscleGroup;
  final String trackingType;
  final String? equipment;
  final String difficulty;
  final String? description;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DocumentSyncMetadata? syncMetadata;

  Map<String, Object?> toCreateMap() => {
    'exerciseId': exerciseId,
    'name': name,
    'muscleGroup': muscleGroup,
    'trackingType': trackingType,
    'equipment': equipment,
    'difficulty': difficulty,
    'description': description,
    'notes': notes,
    ...FirestoreUserScope.auditCreateTimestamps(),
  };

  Map<String, Object?> toUpdateMap() => {
    'name': name,
    'muscleGroup': muscleGroup,
    'trackingType': trackingType,
    'equipment': equipment,
    'difficulty': difficulty,
    'description': description,
    'notes': notes,
    ...FirestoreUserScope.auditUpdateTimestamp(),
  };

  ExerciseItem toExerciseItem() => ExerciseItem(
    exerciseId: exerciseId,
    name: name,
    muscleGroup: muscleGroup,
    trackingType: trackingType,
    equipment: equipment ?? 'none',
    difficulty: difficulty,
    description: description ?? 'User custom exercise.',
    instructions: [
      if (notes != null && notes!.isNotEmpty)
        notes!
      else
        'Follow your personal form cues.',
    ],
  );
}

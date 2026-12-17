import '../../../core/utils/value_validators.dart';

/// Bundled exercise library item matching approved tracking and difficulty enums.
class ExerciseItem {
  const ExerciseItem({
    required this.exerciseId,
    required this.name,
    required this.muscleGroup,
    required this.trackingType,
    required this.equipment,
    required this.difficulty,
    required this.description,
    required this.instructions,
  });

  factory ExerciseItem.fromJson(Map<String, dynamic> json) {
    final trackingType = ValueValidators.requireNonEmptyText(
      json['trackingType'] as String?,
      maxLength: 32,
      label: 'trackingType',
    );
    if (!allowedTrackingTypes.contains(trackingType)) {
      throw FormatException('Unsupported trackingType: $trackingType');
    }
    final difficulty = ValueValidators.requireNonEmptyText(
      json['difficulty'] as String?,
      maxLength: 32,
      label: 'difficulty',
    );
    if (!allowedDifficulties.contains(difficulty)) {
      throw FormatException('Unsupported difficulty: $difficulty');
    }
    final rawInstructions = (json['instructions'] as List<dynamic>? ?? [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (rawInstructions.isEmpty) {
      throw const FormatException('Exercise instructions are required.');
    }
    return ExerciseItem(
      exerciseId: ValueValidators.requireNonEmptyText(
        json['exerciseId'] as String?,
        label: 'exerciseId',
      ),
      name: ValueValidators.requireNonEmptyText(
        json['name'] as String?,
        label: 'name',
      ),
      muscleGroup: ValueValidators.requireNonEmptyText(
        json['muscleGroup'] as String?,
        maxLength: 80,
        label: 'muscleGroup',
      ),
      trackingType: trackingType,
      equipment: ValueValidators.requireNonEmptyText(
        json['equipment'] as String?,
        maxLength: 80,
        label: 'equipment',
      ),
      difficulty: difficulty,
      description: ValueValidators.requireNonEmptyText(
        json['description'] as String?,
        maxLength: 1000,
        label: 'description',
      ),
      instructions: List.unmodifiable(rawInstructions),
    );
  }

  static const Set<String> allowedTrackingTypes = {
    'strength',
    'bodyweight',
    'cardio',
    'time_based',
  };

  static const Set<String> allowedDifficulties = {
    'beginner',
    'intermediate',
    'advanced',
  };

  final String exerciseId;
  final String name;
  final String muscleGroup;
  final String trackingType;
  final String equipment;
  final String difficulty;
  final String description;
  final List<String> instructions;
}

/// Exercise entry inside a bundled workout template, aligned with
/// `workout_plans.exercises` snapshot fields.
class WorkoutTemplateExercise {
  const WorkoutTemplateExercise({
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

  factory WorkoutTemplateExercise.fromJson(Map<String, dynamic> json) {
    final trackingType = ValueValidators.requireNonEmptyText(
      json['trackingType'] as String?,
      maxLength: 32,
      label: 'trackingType',
    );
    if (!ExerciseItem.allowedTrackingTypes.contains(trackingType)) {
      throw FormatException('Unsupported trackingType: $trackingType');
    }
    return WorkoutTemplateExercise(
      exerciseId: ValueValidators.requireNonEmptyText(
        json['exerciseId'] as String?,
        label: 'exerciseId',
      ),
      name: ValueValidators.requireNonEmptyText(
        json['name'] as String?,
        label: 'name',
      ),
      trackingType: trackingType,
      targetSets: json['targetSets'] == null
          ? null
          : ValueValidators.requirePositiveInt(
              (json['targetSets'] as num).toInt(),
              label: 'targetSets',
            ),
      targetReps: json['targetReps'] == null
          ? null
          : ValueValidators.requirePositiveInt(
              (json['targetReps'] as num).toInt(),
              label: 'targetReps',
            ),
      targetWeightKg: ValueValidators.optionalNonNegativeFinite(
        json['targetWeightKg'] as num?,
        label: 'targetWeightKg',
      ),
      targetDurationSeconds: json['targetDurationSeconds'] == null
          ? null
          : ValueValidators.requirePositiveInt(
              (json['targetDurationSeconds'] as num).toInt(),
              label: 'targetDurationSeconds',
            ),
      targetDistanceMeters: ValueValidators.optionalNonNegativeFinite(
        json['targetDistanceMeters'] as num?,
        label: 'targetDistanceMeters',
      ),
      restSeconds: json['restSeconds'] == null
          ? null
          : ValueValidators.requireNonNegativeInt(
              (json['restSeconds'] as num).toInt(),
              label: 'restSeconds',
            ),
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
}

/// Bundled workout template aligned with `workout_plans` location & difficulty contracts.
class WorkoutTemplate {
  const WorkoutTemplate({
    required this.templateId,
    required this.workoutName,
    required this.location,
    required this.difficulty,
    required this.estimatedDurationMinutes,
    required this.focus,
    required this.notes,
    required this.exercises,
  });

  factory WorkoutTemplate.fromJson(Map<String, dynamic> json) {
    final location = ValueValidators.requireNonEmptyText(
      json['location'] as String?,
      maxLength: 32,
      label: 'location',
    );
    if (!allowedLocations.contains(location)) {
      throw FormatException('Unsupported location: $location');
    }
    final difficulty = ValueValidators.requireNonEmptyText(
      json['difficulty'] as String?,
      maxLength: 32,
      label: 'difficulty',
    );
    if (!ExerciseItem.allowedDifficulties.contains(difficulty)) {
      throw FormatException('Unsupported difficulty: $difficulty');
    }
    final exercises = (json['exercises'] as List<dynamic>? ?? [])
        .map((e) => WorkoutTemplateExercise.fromJson(e as Map<String, dynamic>))
        .toList();
    if (exercises.isEmpty || exercises.length > 50) {
      throw const FormatException(
        'Workout template must contain between 1 and 50 exercises.',
      );
    }
    return WorkoutTemplate(
      templateId: ValueValidators.requireNonEmptyText(
        json['templateId'] as String?,
        label: 'templateId',
      ),
      workoutName: ValueValidators.requireNonEmptyText(
        json['workoutName'] as String?,
        label: 'workoutName',
      ),
      location: location,
      difficulty: difficulty,
      estimatedDurationMinutes: ValueValidators.requirePositiveInt(
        (json['estimatedDurationMinutes'] as num?)?.toInt(),
        label: 'estimatedDurationMinutes',
      ),
      focus: ValueValidators.requireNonEmptyText(
        json['focus'] as String?,
        maxLength: 60,
        label: 'focus',
      ),
      notes: ValueValidators.requireNonEmptyText(
        json['notes'] as String?,
        maxLength: 1000,
        label: 'notes',
      ),
      exercises: List.unmodifiable(exercises),
    );
  }

  static const Set<String> allowedLocations = {
    'home',
    'gym',
    'outdoors',
    'no_preference',
  };

  final String templateId;
  final String workoutName;
  final String location;
  final String difficulty;
  final int estimatedDurationMinutes;
  final String focus;
  final String notes;
  final List<WorkoutTemplateExercise> exercises;
}

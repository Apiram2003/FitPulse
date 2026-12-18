import 'package:cloud_firestore/cloud_firestore.dart';

/// Approved Firestore goal categories (`users/{uid}/fitness_goals`).
enum GoalCategory {
  workout('workout', 'Workout'),
  nutrition('nutrition', 'Nutrition'),
  hydration('hydration', 'Hydration'),
  sleep('sleep', 'Sleep'),
  weight('weight', 'Weight');

  const GoalCategory(this.wireValue, this.label);
  final String wireValue;
  final String label;

  static GoalCategory fromWire(String? value) {
    return GoalCategory.values.firstWhere(
      (e) => e.wireValue == value,
      orElse: () => GoalCategory.workout,
    );
  }

  List<GoalMetricType> get allowedMetrics {
    switch (this) {
      case GoalCategory.workout:
        return const [
          GoalMetricType.workoutCount,
          GoalMetricType.workoutDurationMinutes,
        ];
      case GoalCategory.nutrition:
        return const [
          GoalMetricType.calories,
          GoalMetricType.proteinG,
          GoalMetricType.carbohydratesG,
          GoalMetricType.fatG,
          GoalMetricType.fibreG,
        ];
      case GoalCategory.hydration:
        return const [GoalMetricType.waterMl];
      case GoalCategory.sleep:
        return const [GoalMetricType.sleepMinutes];
      case GoalCategory.weight:
        return const [GoalMetricType.weightKg];
    }
  }
}

/// Approved Firestore goal metric types and their paired measurement units.
enum GoalMetricType {
  workoutCount('workout_count', 'Workout Sessions', 'sessions'),
  workoutDurationMinutes('workout_duration_minutes', 'Workout Duration', 'min'),
  calories('calories', 'Calories', 'kcal'),
  proteinG('protein_g', 'Protein', 'g'),
  carbohydratesG('carbohydrates_g', 'Carbohydrates', 'g'),
  fatG('fat_g', 'Fat', 'g'),
  fibreG('fibre_g', 'Fibre', 'g'),
  waterMl('water_ml', 'Water Intake', 'ml'),
  sleepMinutes('sleep_minutes', 'Sleep Duration', 'min'),
  weightKg('weight_kg', 'Body Weight', 'kg');

  const GoalMetricType(this.wireValue, this.label, this.unit);
  final String wireValue;
  final String label;
  final String unit;

  static GoalMetricType fromWire(String? value) {
    return GoalMetricType.values.firstWhere(
      (e) => e.wireValue == value,
      orElse: () => GoalMetricType.workoutCount,
    );
  }
}

/// Approved comparison types for fitness goals.
enum GoalComparisonType {
  minimum('minimum', 'At least'),
  maximum('maximum', 'At most'),
  target('target', 'Target'),
  range('range', 'Range');

  const GoalComparisonType(this.wireValue, this.label);
  final String wireValue;
  final String label;

  static GoalComparisonType fromWire(String? value) {
    return GoalComparisonType.values.firstWhere(
      (e) => e.wireValue == value,
      orElse: () => GoalComparisonType.minimum,
    );
  }
}

/// Approved goal frequencies.
enum GoalFrequency {
  daily('daily', 'Daily'),
  weekly('weekly', 'Weekly'),
  longTerm('long_term', 'Long-term');

  const GoalFrequency(this.wireValue, this.label);
  final String wireValue;
  final String label;

  static GoalFrequency fromWire(String? value) {
    return GoalFrequency.values.firstWhere(
      (e) => e.wireValue == value,
      orElse: () => GoalFrequency.daily,
    );
  }
}

/// Approved goal lifecycle statuses.
enum GoalStatus {
  active('active', 'Active'),
  paused('paused', 'Paused'),
  completed('completed', 'Completed');

  const GoalStatus(this.wireValue, this.label);
  final String wireValue;
  final String label;

  static GoalStatus fromWire(String? value) {
    return GoalStatus.values.firstWhere(
      (e) => e.wireValue == value,
      orElse: () => GoalStatus.active,
    );
  }
}

/// Approved achievement statuses for `goal_history`.
enum GoalAchievementStatus {
  achieved('achieved', 'Achieved'),
  notAchieved('not_achieved', 'Not achieved'),
  inProgress('in_progress', 'In progress'),
  notApplicable('not_applicable', 'Not applicable');

  const GoalAchievementStatus(this.wireValue, this.label);
  final String wireValue;
  final String label;

  static GoalAchievementStatus fromWire(String? value) {
    return GoalAchievementStatus.values.firstWhere(
      (e) => e.wireValue == value,
      orElse: () => GoalAchievementStatus.notApplicable,
    );
  }
}

/// Strongly typed model aligned with `users/{uid}/fitness_goals/{goalId}`.
class FitnessGoal {
  const FitnessGoal({
    required this.goalId,
    required this.goalName,
    required this.category,
    required this.metricType,
    required this.comparisonType,
    required this.unit,
    required this.frequency,
    required this.startDate,
    required this.status,
    required this.reminderEnabled,
    this.targetValue,
    this.minimumTarget,
    this.maximumTarget,
    this.startingValue,
    this.endDate,
    this.createdAt,
    this.updatedAt,
    this.hasPendingWrites = false,
    this.isFromCache = false,
  });

  final String goalId;
  final String goalName;
  final GoalCategory category;
  final GoalMetricType metricType;
  final GoalComparisonType comparisonType;
  final double? targetValue;
  final double? minimumTarget;
  final double? maximumTarget;
  final double? startingValue;
  final String unit;
  final GoalFrequency frequency;
  final String startDate;
  final String? endDate;
  final GoalStatus status;
  final bool reminderEnabled;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool hasPendingWrites;
  final bool isFromCache;

  /// Validates goal fields against the approved Firestore contract.
  static String? validate({
    required String goalName,
    required GoalCategory category,
    required GoalMetricType metricType,
    required GoalComparisonType comparisonType,
    required String unit,
    required String startDate,
    String? endDate,
    double? targetValue,
    double? minimumTarget,
    double? maximumTarget,
    double? startingValue,
  }) {
    final trimmedName = goalName.trim();
    if (trimmedName.isEmpty || trimmedName.length > 120) {
      return 'Goal name must be 1 to 120 characters.';
    }
    if (!category.allowedMetrics.contains(metricType)) {
      return '${metricType.label} is not valid for ${category.label}.';
    }
    if (unit != metricType.unit) {
      return 'Unit must be ${metricType.unit} for ${metricType.label}.';
    }
    if (comparisonType == GoalComparisonType.range) {
      if (minimumTarget == null ||
          !minimumTarget.isFinite ||
          minimumTarget <= 0 ||
          maximumTarget == null ||
          !maximumTarget.isFinite ||
          maximumTarget <= 0) {
        return 'Enter positive finite minimum and maximum targets.';
      }
      if (minimumTarget > maximumTarget) {
        return 'Minimum target cannot exceed maximum target.';
      }
    } else {
      if (targetValue == null || !targetValue.isFinite || targetValue <= 0) {
        return 'Target value must be a positive finite number.';
      }
    }
    if (startingValue != null &&
        (!startingValue.isFinite || startingValue <= 0)) {
      return 'Starting value must be positive when provided.';
    }
    if (endDate != null && endDate.compareTo(startDate) < 0) {
      return 'End date cannot be earlier than start date.';
    }
    return null;
  }

  factory FitnessGoal.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return FitnessGoal(
      goalId: (data['goalId'] as String?) ?? doc.id,
      goalName: (data['goalName'] as String?) ?? '',
      category: GoalCategory.fromWire(data['category'] as String?),
      metricType: GoalMetricType.fromWire(data['metricType'] as String?),
      comparisonType: GoalComparisonType.fromWire(
        data['comparisonType'] as String?,
      ),
      targetValue: (data['targetValue'] as num?)?.toDouble(),
      minimumTarget: (data['minimumTarget'] as num?)?.toDouble(),
      maximumTarget: (data['maximumTarget'] as num?)?.toDouble(),
      startingValue: (data['startingValue'] as num?)?.toDouble(),
      unit: (data['unit'] as String?) ?? '',
      frequency: GoalFrequency.fromWire(data['frequency'] as String?),
      startDate: (data['startDate'] as String?) ?? '',
      endDate: data['endDate'] as String?,
      status: GoalStatus.fromWire(data['status'] as String?),
      reminderEnabled: (data['reminderEnabled'] as bool?) ?? false,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate().toLocal(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate().toLocal(),
      hasPendingWrites: doc.metadata.hasPendingWrites,
      isFromCache: doc.metadata.isFromCache,
    );
  }

  Map<String, dynamic> toCreateMap() => {
    'goalId': goalId,
    'goalName': goalName.trim(),
    'category': category.wireValue,
    'metricType': metricType.wireValue,
    'comparisonType': comparisonType.wireValue,
    if (targetValue != null) 'targetValue': targetValue,
    if (minimumTarget != null) 'minimumTarget': minimumTarget,
    if (maximumTarget != null) 'maximumTarget': maximumTarget,
    if (startingValue != null) 'startingValue': startingValue,
    'unit': unit,
    'frequency': frequency.wireValue,
    'startDate': startDate,
    'endDate': endDate,
    'status': status.wireValue,
    'reminderEnabled': reminderEnabled,
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  };

  Map<String, dynamic> toUpdateMap() => {
    'goalId': goalId,
    'goalName': goalName.trim(),
    'category': category.wireValue,
    'metricType': metricType.wireValue,
    'comparisonType': comparisonType.wireValue,
    'targetValue': targetValue,
    'minimumTarget': minimumTarget,
    'maximumTarget': maximumTarget,
    'startingValue': startingValue,
    'unit': unit,
    'frequency': frequency.wireValue,
    'startDate': startDate,
    'endDate': endDate,
    'status': status.wireValue,
    'reminderEnabled': reminderEnabled,
    'updatedAt': FieldValue.serverTimestamp(),
  };

  Map<String, dynamic> toTargetSnapshotMap() => {
    'metricType': metricType.wireValue,
    'comparisonType': comparisonType.wireValue,
    if (targetValue != null) 'targetValue': targetValue,
    if (minimumTarget != null) 'minimumTarget': minimumTarget,
    if (maximumTarget != null) 'maximumTarget': maximumTarget,
    if (startingValue != null) 'startingValue': startingValue,
    'unit': unit,
    'frequency': frequency.wireValue,
  };

  FitnessGoal copyWith({
    String? goalId,
    String? goalName,
    GoalCategory? category,
    GoalMetricType? metricType,
    GoalComparisonType? comparisonType,
    double? targetValue,
    bool clearTargetValue = false,
    double? minimumTarget,
    bool clearMinimumTarget = false,
    double? maximumTarget,
    bool clearMaximumTarget = false,
    double? startingValue,
    bool clearStartingValue = false,
    String? unit,
    GoalFrequency? frequency,
    String? startDate,
    String? endDate,
    bool clearEndDate = false,
    GoalStatus? status,
    bool? reminderEnabled,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? hasPendingWrites,
    bool? isFromCache,
  }) {
    return FitnessGoal(
      goalId: goalId ?? this.goalId,
      goalName: goalName ?? this.goalName,
      category: category ?? this.category,
      metricType: metricType ?? this.metricType,
      comparisonType: comparisonType ?? this.comparisonType,
      targetValue: clearTargetValue ? null : (targetValue ?? this.targetValue),
      minimumTarget: clearMinimumTarget
          ? null
          : (minimumTarget ?? this.minimumTarget),
      maximumTarget: clearMaximumTarget
          ? null
          : (maximumTarget ?? this.maximumTarget),
      startingValue: clearStartingValue
          ? null
          : (startingValue ?? this.startingValue),
      unit: unit ?? this.unit,
      frequency: frequency ?? this.frequency,
      startDate: startDate ?? this.startDate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      status: status ?? this.status,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hasPendingWrites: hasPendingWrites ?? this.hasPendingWrites,
      isFromCache: isFromCache ?? this.isFromCache,
    );
  }
}

/// Strongly typed model aligned with `users/{uid}/goal_history/{historyId}`.
class GoalHistoryEntry {
  const GoalHistoryEntry({
    required this.historyId,
    required this.goalId,
    required this.recordDate,
    required this.targetSnapshot,
    required this.achievementStatus,
    this.actualValue,
    this.progressPercentage,
    this.calculatedAt,
    this.hasPendingWrites = false,
    this.isFromCache = false,
  });

  final String historyId;
  final String goalId;
  final String recordDate;
  final Map<String, dynamic> targetSnapshot;
  final double? actualValue;
  final GoalAchievementStatus achievementStatus;
  final double? progressPercentage;
  final DateTime? calculatedAt;
  final bool hasPendingWrites;
  final bool isFromCache;

  static String buildHistoryId(String goalId, String recordDate) =>
      '${goalId}_$recordDate';

  factory GoalHistoryEntry.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return GoalHistoryEntry(
      historyId: (data['historyId'] as String?) ?? doc.id,
      goalId: (data['goalId'] as String?) ?? '',
      recordDate: (data['recordDate'] as String?) ?? '',
      targetSnapshot: Map<String, dynamic>.from(
        (data['targetSnapshot'] as Map?) ?? const {},
      ),
      actualValue: (data['actualValue'] as num?)?.toDouble(),
      achievementStatus: GoalAchievementStatus.fromWire(
        data['achievementStatus'] as String?,
      ),
      progressPercentage: (data['progressPercentage'] as num?)?.toDouble(),
      calculatedAt: (data['calculatedAt'] as Timestamp?)?.toDate().toLocal(),
      hasPendingWrites: doc.metadata.hasPendingWrites,
      isFromCache: doc.metadata.isFromCache,
    );
  }

  Map<String, dynamic> toCreateMap() => {
    'historyId': historyId,
    'goalId': goalId,
    'recordDate': recordDate,
    'targetSnapshot': targetSnapshot,
    'actualValue': actualValue,
    'achievementStatus': achievementStatus.wireValue,
    'progressPercentage': progressPercentage,
    'calculatedAt': FieldValue.serverTimestamp(),
  };

  /// Updates only fields permitted by `firestore.rules` (preserves immutable
  /// `historyId`, `goalId`, `recordDate`, and `targetSnapshot`).
  Map<String, dynamic> toRecalculateUpdateMap() => {
    'actualValue': actualValue,
    'achievementStatus': achievementStatus.wireValue,
    'progressPercentage': progressPercentage,
    'calculatedAt': FieldValue.serverTimestamp(),
  };
}

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/firestore_helpers.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/value_validators.dart';
import 'meal_food_item.dart';
import 'meal_record.dart';
import 'nutrition_calculator.dart';

/// User-owned meal plan stored at `users/{uid}/meal_plans/{mealPlanId}`.
class MealPlan {
  const MealPlan({
    required this.mealPlanId,
    required this.mealCategory,
    required this.plannedDate,
    required this.plannedTime,
    required this.foodItems,
    required this.estimatedCalories,
    required this.status,
    this.consumedMealId,
    this.notes,
    this.createdAt,
    this.updatedAt,
    this.syncMetadata,
  });

  static const List<String> allowedStatuses = [
    'planned',
    'consumed',
    'skipped',
    'cancelled',
  ];

  factory MealPlan.validated({
    required String mealPlanId,
    required String mealCategory,
    required String plannedDate,
    required String plannedTime,
    required List<MealFoodItem> foodItems,
    String status = 'planned',
    String? consumedMealId,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    DocumentSyncMetadata? syncMetadata,
  }) {
    final cleanId = ValueValidators.requireNonEmptyText(
      mealPlanId,
      maxLength: 120,
      label: 'Meal plan ID',
    );
    if (!MealRecord.allowedCategories.contains(mealCategory)) {
      throw FormatException('Unsupported meal category: $mealCategory');
    }
    if (FitPulseDateTime.tryParseLocalDate(plannedDate) == null) {
      throw FormatException('Invalid plannedDate: $plannedDate');
    }
    if (!FitPulseDateTime.isValidLocalTime(plannedTime)) {
      throw FormatException('Invalid plannedTime: $plannedTime');
    }
    if (!allowedStatuses.contains(status)) {
      throw FormatException('Unsupported meal plan status: $status');
    }
    if (foodItems.isEmpty || foodItems.length > 50) {
      throw const FormatException(
        'Meal plan must include between 1 and 50 food items.',
      );
    }
    final totals = NutritionCalculator.sumFoodItems(foodItems);
    return MealPlan(
      mealPlanId: cleanId,
      mealCategory: mealCategory,
      plannedDate: plannedDate,
      plannedTime: plannedTime,
      foodItems: List.unmodifiable(foodItems),
      estimatedCalories: totals.caloriesKcal,
      status: status,
      consumedMealId: ValueValidators.optionalText(
        consumedMealId,
        maxLength: 120,
        label: 'Consumed meal ID',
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

  factory MealPlan.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final items = (data['foodItems'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(MealFoodItem.fromMap)
        .toList();
    return MealPlan(
      mealPlanId: (data['mealPlanId'] as String?) ?? doc.id,
      mealCategory: (data['mealCategory'] as String?) ?? 'breakfast',
      plannedDate:
          (data['plannedDate'] as String?) ??
          FitPulseDateTime.formatLocalDate(DateTime.now()),
      plannedTime: (data['plannedTime'] as String?) ?? '08:00',
      foodItems: List.unmodifiable(items),
      estimatedCalories: (data['estimatedCalories'] as num? ?? 0).toDouble(),
      status: (data['status'] as String?) ?? 'planned',
      consumedMealId: data['consumedMealId'] as String?,
      notes: data['notes'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      syncMetadata: DocumentSyncMetadata.fromSnapshot(doc.metadata),
    );
  }

  final String mealPlanId;
  final String mealCategory;
  final String plannedDate;
  final String plannedTime;
  final List<MealFoodItem> foodItems;
  final double estimatedCalories;
  final String status;
  final String? consumedMealId;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DocumentSyncMetadata? syncMetadata;

  /// Deterministic meal-record ID for idempotent plan consumption.
  String get deterministicMealId => 'meal_from_$mealPlanId';

  Map<String, Object?> toCreateMap() => {
    'mealPlanId': mealPlanId,
    'mealCategory': mealCategory,
    'plannedDate': plannedDate,
    'plannedTime': plannedTime,
    'foodItems': [for (final f in foodItems) f.toMap()],
    'estimatedCalories': estimatedCalories,
    'status': status,
    if (consumedMealId != null) 'consumedMealId': consumedMealId,
    if (notes != null) 'notes': notes,
    ...FirestoreUserScope.auditCreateTimestamps(),
  };

  Map<String, Object?> toUpdateMap() => {
    'mealCategory': mealCategory,
    'plannedDate': plannedDate,
    'plannedTime': plannedTime,
    'foodItems': [for (final f in foodItems) f.toMap()],
    'estimatedCalories': estimatedCalories,
    'status': status,
    'consumedMealId': consumedMealId,
    'notes': notes,
    ...FirestoreUserScope.auditUpdateTimestamp(),
  };
}

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/firestore_helpers.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/value_validators.dart';
import 'meal_food_item.dart';
import 'nutrition_calculator.dart';

/// User-owned meal record stored at `users/{uid}/meal_records/{mealId}`.
class MealRecord {
  const MealRecord({
    required this.mealId,
    required this.mealCategory,
    required this.mealDate,
    required this.recordedAt,
    required this.foodItems,
    required this.totalCalories,
    required this.totalProtein,
    required this.totalCarbohydrates,
    required this.totalFat,
    this.totalFibre,
    this.sourceMealPlanId,
    this.notes,
    this.createdAt,
    this.updatedAt,
    this.syncMetadata,
  });

  static const List<String> allowedCategories = [
    'breakfast',
    'lunch',
    'dinner',
    'snacks',
  ];

  factory MealRecord.validated({
    required String mealId,
    required String mealCategory,
    required String mealDate,
    required DateTime recordedAt,
    required List<MealFoodItem> foodItems,
    String? sourceMealPlanId,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    DocumentSyncMetadata? syncMetadata,
  }) {
    final cleanId = ValueValidators.requireNonEmptyText(
      mealId,
      maxLength: 120,
      label: 'Meal ID',
    );
    if (!allowedCategories.contains(mealCategory)) {
      throw FormatException('Unsupported meal category: $mealCategory');
    }
    if (FitPulseDateTime.tryParseLocalDate(mealDate) == null) {
      throw FormatException('Invalid mealDate: $mealDate');
    }
    if (foodItems.isEmpty || foodItems.length > 50) {
      throw const FormatException(
        'Meal record must include between 1 and 50 food items.',
      );
    }
    final totals = NutritionCalculator.sumFoodItems(foodItems);
    return MealRecord(
      mealId: cleanId,
      mealCategory: mealCategory,
      mealDate: mealDate,
      recordedAt: recordedAt,
      foodItems: List.unmodifiable(foodItems),
      totalCalories: totals.caloriesKcal,
      totalProtein: totals.proteinG,
      totalCarbohydrates: totals.carbohydratesG,
      totalFat: totals.fatG,
      totalFibre: totals.completeFibreG,
      sourceMealPlanId: ValueValidators.optionalText(
        sourceMealPlanId,
        maxLength: 120,
        label: 'Source meal plan ID',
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

  factory MealRecord.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final items = (data['foodItems'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(MealFoodItem.fromMap)
        .toList();
    return MealRecord(
      mealId: (data['mealId'] as String?) ?? doc.id,
      mealCategory: (data['mealCategory'] as String?) ?? 'breakfast',
      mealDate:
          (data['mealDate'] as String?) ??
          FitPulseDateTime.formatLocalDate(DateTime.now()),
      recordedAt:
          (data['recordedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      foodItems: List.unmodifiable(items),
      totalCalories: (data['totalCalories'] as num? ?? 0).toDouble(),
      totalProtein: (data['totalProtein'] as num? ?? 0).toDouble(),
      totalCarbohydrates: (data['totalCarbohydrates'] as num? ?? 0).toDouble(),
      totalFat: (data['totalFat'] as num? ?? 0).toDouble(),
      totalFibre: (data['totalFibre'] as num?)?.toDouble(),
      sourceMealPlanId: data['sourceMealPlanId'] as String?,
      notes: data['notes'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      syncMetadata: DocumentSyncMetadata.fromSnapshot(doc.metadata),
    );
  }

  final String mealId;
  final String mealCategory;
  final String mealDate;
  final DateTime recordedAt;
  final List<MealFoodItem> foodItems;
  final double totalCalories;
  final double totalProtein;
  final double totalCarbohydrates;
  final double totalFat;
  final double? totalFibre;
  final String? sourceMealPlanId;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DocumentSyncMetadata? syncMetadata;

  NutritionTotals get computedTotals =>
      NutritionCalculator.sumFoodItems(foodItems);

  Map<String, Object?> toCreateMap() => {
    'mealId': mealId,
    'mealCategory': mealCategory,
    'mealDate': mealDate,
    'recordedAt': Timestamp.fromDate(recordedAt),
    'foodItems': [for (final f in foodItems) f.toMap()],
    'totalCalories': totalCalories,
    'totalProtein': totalProtein,
    'totalCarbohydrates': totalCarbohydrates,
    'totalFat': totalFat,
    'totalFibre': totalFibre,
    if (sourceMealPlanId != null) 'sourceMealPlanId': sourceMealPlanId,
    if (notes != null) 'notes': notes,
    ...FirestoreUserScope.auditCreateTimestamps(),
  };

  Map<String, Object?> toUpdateMap() => {
    'mealCategory': mealCategory,
    'mealDate': mealDate,
    'recordedAt': Timestamp.fromDate(recordedAt),
    'foodItems': [for (final f in foodItems) f.toMap()],
    'totalCalories': totalCalories,
    'totalProtein': totalProtein,
    'totalCarbohydrates': totalCarbohydrates,
    'totalFat': totalFat,
    'totalFibre': totalFibre,
    'sourceMealPlanId': sourceMealPlanId,
    'notes': notes,
    ...FirestoreUserScope.auditUpdateTimestamp(),
  };
}

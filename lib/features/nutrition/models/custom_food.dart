import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/firestore_helpers.dart';
import '../../../core/utils/value_validators.dart';
import 'food_item.dart';

/// User-owned custom food stored at `users/{uid}/custom_foods/{foodId}`.
class CustomFood {
  const CustomFood({
    required this.foodId,
    required this.foodName,
    required this.category,
    required this.origin,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbohydratesPer100g,
    required this.fatPer100g,
    this.fibrePer100g,
    required this.servingSizes,
    required this.nutritionSource,
    this.createdAt,
    this.updatedAt,
    this.syncMetadata,
  });

  static const List<String> allowedCategories = [
    'grains',
    'legumes',
    'protein',
    'dairy',
    'vegetables',
    'fruits',
    'condiments',
    'mixed_meals',
    'beverages',
    'snacks',
    'other',
  ];

  static const List<String> allowedOrigins = [
    'sri_lankan',
    'international',
    'custom',
  ];

  factory CustomFood.validated({
    required String foodId,
    required String foodName,
    required String category,
    required String origin,
    required double caloriesPer100g,
    required double proteinPer100g,
    required double carbohydratesPer100g,
    required double fatPer100g,
    double? fibrePer100g,
    required List<FoodServingSize> servingSizes,
    required String nutritionSource,
    DateTime? createdAt,
    DateTime? updatedAt,
    DocumentSyncMetadata? syncMetadata,
  }) {
    final cleanId = ValueValidators.requireNonEmptyText(
      foodId,
      maxLength: 120,
      label: 'Food ID',
    );
    if (servingSizes.length > 20) {
      throw const FormatException('Maximum 20 serving sizes are allowed.');
    }
    return CustomFood(
      foodId: cleanId,
      foodName: ValueValidators.requireNonEmptyText(
        foodName,
        maxLength: 120,
        label: 'Food name',
      ),
      category: ValueValidators.requireNonEmptyText(
        category,
        maxLength: 80,
        label: 'Category',
      ),
      origin: ValueValidators.requireNonEmptyText(
        origin,
        maxLength: 80,
        label: 'Origin',
      ),
      caloriesPer100g: ValueValidators.requireNonNegativeFinite(
        caloriesPer100g,
        label: 'Calories per 100g',
      ),
      proteinPer100g: ValueValidators.requireNonNegativeFinite(
        proteinPer100g,
        label: 'Protein per 100g',
      ),
      carbohydratesPer100g: ValueValidators.requireNonNegativeFinite(
        carbohydratesPer100g,
        label: 'Carbohydrates per 100g',
      ),
      fatPer100g: ValueValidators.requireNonNegativeFinite(
        fatPer100g,
        label: 'Fat per 100g',
      ),
      fibrePer100g: ValueValidators.optionalNonNegativeFinite(
        fibrePer100g,
        label: 'Fibre per 100g',
      ),
      servingSizes: List.unmodifiable(servingSizes),
      nutritionSource: ValueValidators.requireNonEmptyText(
        nutritionSource,
        maxLength: 120,
        label: 'Nutrition source',
      ),
      createdAt: createdAt,
      updatedAt: updatedAt,
      syncMetadata: syncMetadata,
    );
  }

  factory CustomFood.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawServings = data['servingSizes'] as List<dynamic>? ?? const [];
    final servings = rawServings
        .whereType<Map<String, dynamic>>()
        .map(FoodServingSize.fromJson)
        .toList();
    return CustomFood.validated(
      foodId: (data['foodId'] as String?) ?? doc.id,
      foodName: (data['foodName'] as String?) ?? '',
      category: (data['category'] as String?) ?? 'other',
      origin: (data['origin'] as String?) ?? 'custom',
      caloriesPer100g: (data['caloriesPer100g'] as num? ?? 0).toDouble(),
      proteinPer100g: (data['proteinPer100g'] as num? ?? 0).toDouble(),
      carbohydratesPer100g: (data['carbohydratesPer100g'] as num? ?? 0)
          .toDouble(),
      fatPer100g: (data['fatPer100g'] as num? ?? 0).toDouble(),
      fibrePer100g: (data['fibrePer100g'] as num?)?.toDouble(),
      servingSizes: servings,
      nutritionSource:
          (data['nutritionSource'] as String?) ?? 'User Custom Entry',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      syncMetadata: DocumentSyncMetadata.fromSnapshot(doc.metadata),
    );
  }

  final String foodId;
  final String foodName;
  final String category;
  final String origin;
  final double caloriesPer100g;
  final double proteinPer100g;
  final double carbohydratesPer100g;
  final double fatPer100g;
  final double? fibrePer100g;
  final List<FoodServingSize> servingSizes;
  final String nutritionSource;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DocumentSyncMetadata? syncMetadata;

  Map<String, Object?> toCreateMap() => {
    'foodId': foodId,
    'foodName': foodName,
    'category': category,
    'origin': origin,
    'caloriesPer100g': caloriesPer100g,
    'proteinPer100g': proteinPer100g,
    'carbohydratesPer100g': carbohydratesPer100g,
    'fatPer100g': fatPer100g,
    'fibrePer100g': fibrePer100g,
    'servingSizes': [
      for (final s in servingSizes) {'label': s.label, 'grams': s.grams},
    ],
    'nutritionSource': nutritionSource,
    ...FirestoreUserScope.auditCreateTimestamps(),
  };

  Map<String, Object?> toUpdateMap() => {
    'foodName': foodName,
    'category': category,
    'origin': origin,
    'caloriesPer100g': caloriesPer100g,
    'proteinPer100g': proteinPer100g,
    'carbohydratesPer100g': carbohydratesPer100g,
    'fatPer100g': fatPer100g,
    'fibrePer100g': fibrePer100g,
    'servingSizes': [
      for (final s in servingSizes) {'label': s.label, 'grams': s.grams},
    ],
    'nutritionSource': nutritionSource,
    ...FirestoreUserScope.auditUpdateTimestamp(),
  };

  FoodItem toFoodItem() => FoodItem(
    foodId: foodId,
    foodName: foodName,
    category: category,
    origin: origin,
    caloriesPer100g: caloriesPer100g,
    proteinPer100g: proteinPer100g,
    carbohydratesPer100g: carbohydratesPer100g,
    fatPer100g: fatPer100g,
    fibrePer100g: fibrePer100g,
    servingSizes: servingSizes.isEmpty
        ? const [FoodServingSize(label: '100 g', grams: 100)]
        : servingSizes,
    nutritionSource: nutritionSource,
    isEstimated: true,
  );
}

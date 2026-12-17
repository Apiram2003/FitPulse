import '../../../core/utils/value_validators.dart';

class FoodServingSize {
  const FoodServingSize({required this.label, required this.grams});

  factory FoodServingSize.fromJson(Map<String, dynamic> json) {
    return FoodServingSize(
      label: ValueValidators.requireNonEmptyText(
        json['label'] as String?,
        maxLength: 80,
        label: 'serving label',
      ),
      grams: ValueValidators.requirePositiveFinite(
        json['grams'] as num?,
        label: 'serving grams',
      ),
    );
  }

  final String label;
  final double grams;
}

/// Calculated macronutrients and optional fibre for a specific gram quantity.
class NutritionBreakdown {
  const NutritionBreakdown({
    required this.grams,
    required this.caloriesKcal,
    required this.proteinG,
    required this.carbohydratesG,
    required this.fatG,
    required this.fibreG,
  });

  final double grams;
  final double caloriesKcal;
  final double proteinG;
  final double carbohydratesG;
  final double fatG;

  /// Null when fibre data is unavailable for the underlying food item.
  final double? fibreG;
}

/// Bundled food library item with per-100g metric nutrition and source metadata.
class FoodItem {
  const FoodItem({
    required this.foodId,
    required this.foodName,
    required this.category,
    required this.origin,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbohydratesPer100g,
    required this.fatPer100g,
    required this.fibrePer100g,
    required this.servingSizes,
    required this.nutritionSource,
    required this.isEstimated,
  });

  factory FoodItem.fromJson(Map<String, dynamic> json) {
    final servings = (json['servingSizes'] as List<dynamic>? ?? [])
        .map((e) => FoodServingSize.fromJson(e as Map<String, dynamic>))
        .toList();
    if (servings.isEmpty || servings.length > 20) {
      throw const FormatException(
        'Food item must define 1 to 20 serving sizes.',
      );
    }
    return FoodItem(
      foodId: ValueValidators.requireNonEmptyText(
        json['foodId'] as String?,
        label: 'foodId',
      ),
      foodName: ValueValidators.requireNonEmptyText(
        json['foodName'] as String?,
        label: 'foodName',
      ),
      category: ValueValidators.requireNonEmptyText(
        json['category'] as String?,
        maxLength: 80,
        label: 'category',
      ),
      origin: ValueValidators.requireNonEmptyText(
        json['origin'] as String?,
        maxLength: 80,
        label: 'origin',
      ),
      caloriesPer100g: ValueValidators.requireNonNegativeFinite(
        json['caloriesPer100g'] as num?,
        label: 'caloriesPer100g',
      ),
      proteinPer100g: ValueValidators.requireNonNegativeFinite(
        json['proteinPer100g'] as num?,
        label: 'proteinPer100g',
      ),
      carbohydratesPer100g: ValueValidators.requireNonNegativeFinite(
        json['carbohydratesPer100g'] as num?,
        label: 'carbohydratesPer100g',
      ),
      fatPer100g: ValueValidators.requireNonNegativeFinite(
        json['fatPer100g'] as num?,
        label: 'fatPer100g',
      ),
      fibrePer100g: ValueValidators.optionalNonNegativeFinite(
        json['fibrePer100g'] as num?,
        label: 'fibrePer100g',
      ),
      servingSizes: List.unmodifiable(servings),
      nutritionSource: ValueValidators.requireNonEmptyText(
        json['nutritionSource'] as String?,
        label: 'nutritionSource',
      ),
      isEstimated: json['isEstimated'] == true,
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
  final bool isEstimated;

  /// Calculates nutrition for [grams] using linear scaling from per-100g values.
  NutritionBreakdown calculateForGrams(double grams) {
    final validGrams = ValueValidators.requirePositiveFinite(
      grams,
      label: 'Quantity (g)',
    );
    final factor = validGrams / 100.0;
    return NutritionBreakdown(
      grams: validGrams,
      caloriesKcal: caloriesPer100g * factor,
      proteinG: proteinPer100g * factor,
      carbohydratesG: carbohydratesPer100g * factor,
      fatG: fatPer100g * factor,
      fibreG: fibrePer100g == null ? null : fibrePer100g! * factor,
    );
  }
}

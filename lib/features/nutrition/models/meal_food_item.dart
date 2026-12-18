import '../../../core/utils/value_validators.dart';
import 'food_item.dart';
import 'nutrition_calculator.dart';

/// Immutable food item snapshot embedded inside `meal_records` and `meal_plans`.
class MealFoodItem {
  const MealFoodItem({
    required this.foodId,
    required this.foodName,
    required this.foodSource,
    required this.quantityGrams,
    this.servingLabel,
    required this.calories,
    required this.protein,
    required this.carbohydrates,
    required this.fat,
    this.fibre,
    this.nutritionSource,
    this.isEstimated = true,
  });

  factory MealFoodItem.fromFoodItem({
    required FoodItem food,
    required String foodSource,
    required double quantityGrams,
    String? servingLabel,
  }) {
    if (foodSource != 'bundled' && foodSource != 'custom') {
      throw FormatException('Unsupported foodSource: $foodSource');
    }
    final cleanQty = ValueValidators.requirePositiveFinite(
      quantityGrams,
      label: 'Quantity (g)',
    );
    if (cleanQty > 10000) {
      throw const FormatException('Quantity (g) must be at most 10000 g.');
    }
    final breakdown = NutritionCalculator.calculateFromPer100g(
      caloriesPer100g: food.caloriesPer100g,
      proteinPer100g: food.proteinPer100g,
      carbohydratesPer100g: food.carbohydratesPer100g,
      fatPer100g: food.fatPer100g,
      fibrePer100g: food.fibrePer100g,
      quantityGrams: cleanQty,
    );
    return MealFoodItem(
      foodId: food.foodId,
      foodName: food.foodName,
      foodSource: foodSource,
      quantityGrams: cleanQty,
      servingLabel: ValueValidators.optionalText(
        servingLabel,
        maxLength: 80,
        label: 'Serving label',
      ),
      calories: breakdown.caloriesKcal,
      protein: breakdown.proteinG,
      carbohydrates: breakdown.carbohydratesG,
      fat: breakdown.fatG,
      fibre: breakdown.fibreG,
      nutritionSource: food.nutritionSource,
      isEstimated: food.isEstimated,
    );
  }

  factory MealFoodItem.fromMap(Map<String, dynamic> map) {
    final source = (map['foodSource'] as String?) ?? 'bundled';
    if (source != 'bundled' && source != 'custom') {
      throw FormatException('Unsupported foodSource: $source');
    }
    return MealFoodItem(
      foodId: ValueValidators.requireNonEmptyText(
        map['foodId'] as String?,
        maxLength: 120,
        label: 'Food ID',
      ),
      foodName: ValueValidators.requireNonEmptyText(
        map['foodName'] as String?,
        maxLength: 120,
        label: 'Food name',
      ),
      foodSource: source,
      quantityGrams: ValueValidators.requirePositiveFinite(
        map['quantityGrams'] as num?,
        label: 'Quantity (g)',
      ),
      servingLabel: ValueValidators.optionalText(
        map['servingLabel'] as String?,
        maxLength: 80,
        label: 'Serving label',
      ),
      calories: ValueValidators.requireNonNegativeFinite(
        map['calories'] as num?,
        label: 'Calories',
      ),
      protein: ValueValidators.requireNonNegativeFinite(
        map['protein'] as num?,
        label: 'Protein',
      ),
      carbohydrates: ValueValidators.requireNonNegativeFinite(
        map['carbohydrates'] as num?,
        label: 'Carbohydrates',
      ),
      fat: ValueValidators.requireNonNegativeFinite(
        map['fat'] as num?,
        label: 'Fat',
      ),
      fibre: ValueValidators.optionalNonNegativeFinite(
        map['fibre'] as num?,
        label: 'Fibre',
      ),
      nutritionSource: map['nutritionSource'] as String?,
      isEstimated: map['isEstimated'] != false,
    );
  }

  final String foodId;
  final String foodName;
  final String foodSource;
  final double quantityGrams;
  final String? servingLabel;
  final double calories;
  final double protein;
  final double carbohydrates;
  final double fat;
  final double? fibre;
  final String? nutritionSource;
  final bool isEstimated;

  Map<String, Object?> toMap() => {
    'foodId': foodId,
    'foodName': foodName,
    'foodSource': foodSource,
    'quantityGrams': quantityGrams,
    if (servingLabel != null) 'servingLabel': servingLabel,
    'calories': calories,
    'protein': protein,
    'carbohydrates': carbohydrates,
    'fat': fat,
    'fibre': fibre,
    if (nutritionSource != null) 'nutritionSource': nutritionSource,
    'isEstimated': isEstimated,
  };

  MealFoodItem withQuantity(double newGrams, {String? newServingLabel}) {
    final cleanQty = ValueValidators.requirePositiveFinite(
      newGrams,
      label: 'Quantity (g)',
    );
    if (cleanQty > 10000) {
      throw const FormatException('Quantity (g) must be at most 10000 g.');
    }
    final ratio = cleanQty / quantityGrams;
    return MealFoodItem(
      foodId: foodId,
      foodName: foodName,
      foodSource: foodSource,
      quantityGrams: cleanQty,
      servingLabel: newServingLabel ?? servingLabel,
      calories: calories * ratio,
      protein: protein * ratio,
      carbohydrates: carbohydrates * ratio,
      fat: fat * ratio,
      fibre: fibre == null ? null : fibre! * ratio,
      nutritionSource: nutritionSource,
      isEstimated: isEstimated,
    );
  }
}

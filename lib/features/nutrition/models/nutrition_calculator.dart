import 'food_item.dart';
import 'meal_food_item.dart';

/// Aggregated nutritional totals with explicit incomplete-fibre tracking.
class NutritionTotals {
  const NutritionTotals({
    required this.caloriesKcal,
    required this.proteinG,
    required this.carbohydratesG,
    required this.fatG,
    required this.knownFibreG,
    required this.hasIncompleteFibre,
    required this.itemCount,
  });

  static const NutritionTotals zero = NutritionTotals(
    caloriesKcal: 0,
    proteinG: 0,
    carbohydratesG: 0,
    fatG: 0,
    knownFibreG: 0,
    hasIncompleteFibre: false,
    itemCount: 0,
  );

  final double caloriesKcal;
  final double proteinG;
  final double carbohydratesG;
  final double fatG;

  /// Sum of known fibre contributions in grams.
  final double knownFibreG;

  /// True when at least one included item had unavailable (`null`) fibre.
  final bool hasIncompleteFibre;

  final int itemCount;

  /// Null when any item had unavailable fibre, matching Firestore contract.
  double? get completeFibreG => hasIncompleteFibre ? null : knownFibreG;

  String formatFibre() {
    if (itemCount == 0) return '0.0 g';
    if (hasIncompleteFibre) {
      return knownFibreG > 0
          ? '${knownFibreG.toStringAsFixed(1)} g (partial)'
          : 'Unavailable';
    }
    return '${knownFibreG.toStringAsFixed(1)} g';
  }
}

/// Daily nutrition summary for a calendar date (`YYYY-MM-DD`).
class DailyNutritionSummary {
  const DailyNutritionSummary({
    required this.dateKey,
    required this.mealCount,
    required this.totals,
  });

  final String dateKey;
  final int mealCount;
  final NutritionTotals totals;

  bool get hasRecordedMeals => mealCount > 0;
}

/// Reusable nutrition calculation and aggregation engine.
///
/// Retains full floating-point precision internally; callers round only for UI
/// display. Never treats unavailable fibre (`null`) as zero.
class NutritionCalculator {
  const NutritionCalculator._();

  static double calculateNutrient(double per100g, double quantityGrams) {
    if (!per100g.isFinite ||
        per100g < 0 ||
        !quantityGrams.isFinite ||
        quantityGrams <= 0) {
      throw const FormatException(
        'Nutrient per 100g must be >= 0 and quantity must be > 0.',
      );
    }
    return per100g * quantityGrams / 100.0;
  }

  static NutritionBreakdown calculateFromPer100g({
    required double caloriesPer100g,
    required double proteinPer100g,
    required double carbohydratesPer100g,
    required double fatPer100g,
    double? fibrePer100g,
    required double quantityGrams,
  }) {
    return NutritionBreakdown(
      grams: quantityGrams,
      caloriesKcal: calculateNutrient(caloriesPer100g, quantityGrams),
      proteinG: calculateNutrient(proteinPer100g, quantityGrams),
      carbohydratesG: calculateNutrient(carbohydratesPer100g, quantityGrams),
      fatG: calculateNutrient(fatPer100g, quantityGrams),
      fibreG: fibrePer100g == null
          ? null
          : calculateNutrient(fibrePer100g, quantityGrams),
    );
  }

  static NutritionTotals sumFoodItems(Iterable<MealFoodItem> items) {
    var calories = 0.0;
    var protein = 0.0;
    var carbs = 0.0;
    var fat = 0.0;
    var fibre = 0.0;
    var incompleteFibre = false;
    var count = 0;

    for (final item in items) {
      count++;
      calories += item.calories;
      protein += item.protein;
      carbs += item.carbohydrates;
      fat += item.fat;
      if (item.fibre == null) {
        incompleteFibre = true;
      } else {
        fibre += item.fibre!;
      }
    }

    if (count == 0) return NutritionTotals.zero;

    return NutritionTotals(
      caloriesKcal: calories,
      proteinG: protein,
      carbohydratesG: carbs,
      fatG: fat,
      knownFibreG: fibre,
      hasIncompleteFibre: incompleteFibre,
      itemCount: count,
    );
  }

  static DailyNutritionSummary summarizeDay(
    String dateKey,
    Iterable<MealFoodItem> dayItems,
    int mealCount,
  ) {
    return DailyNutritionSummary(
      dateKey: dateKey,
      mealCount: mealCount,
      totals: sumFoodItems(dayItems),
    );
  }

  static NutritionTotals sumDailySummaries(
    Iterable<DailyNutritionSummary> days,
  ) {
    var calories = 0.0;
    var protein = 0.0;
    var carbs = 0.0;
    var fat = 0.0;
    var fibre = 0.0;
    var incompleteFibre = false;
    var count = 0;

    for (final day in days) {
      if (!day.hasRecordedMeals) continue;
      count += day.totals.itemCount;
      calories += day.totals.caloriesKcal;
      protein += day.totals.proteinG;
      carbs += day.totals.carbohydratesG;
      fat += day.totals.fatG;
      if (day.totals.hasIncompleteFibre) {
        incompleteFibre = true;
      }
      fibre += day.totals.knownFibreG;
    }

    if (count == 0) return NutritionTotals.zero;

    return NutritionTotals(
      caloriesKcal: calories,
      proteinG: protein,
      carbohydratesG: carbs,
      fatG: fat,
      knownFibreG: fibre,
      hasIncompleteFibre: incompleteFibre,
      itemCount: count,
    );
  }
}

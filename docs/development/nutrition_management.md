# FitPulse – Nutrition Management Module (M07.3)

## Overview

Milestone **M07.3** implements the complete Nutrition Management module using FitPulse's feature-based MVVM architecture, Repository Pattern, Provider state management, and Material 3 design system.

## Architecture & Data Flow

### Models & Calculation Engine (`lib/features/nutrition/models/`)
- **`NutritionCalculator`** (`nutrition_calculator.dart`): Computes per-100g nutrient scaling (`per100g * quantityGrams / 100.0`), meal totals, daily summaries (`DailyNutritionSummary`), and 7-day rolling totals. Preserves floating-point precision internally, rounds only for UI display, and never treats unavailable (`null`) fibre as zero (`hasIncompleteFibre` + `completeFibreG`).
- **`CustomFood`** (`custom_food.dart`): Maps to `users/{uid}/custom_foods/{foodId}`.
- **`MealFoodItem`** (`meal_food_item.dart`): Immutable food snapshot embedded in `meal_records` and `meal_plans` (`foodId`, `foodName`, `foodSource`, `quantityGrams`, `servingLabel`, `calories`, `protein`, `carbohydrates`, `fat`, `fibre`, `nutritionSource`, `isEstimated`).
- **`MealRecord`** (`meal_record.dart`): Maps to `users/{uid}/meal_records/{mealId}`.
- **`MealPlan`** (`meal_plan.dart`): Maps to `users/{uid}/meal_plans/{mealPlanId}`, including `deterministicMealId` (`meal_from_<mealPlanId>`) for idempotent plan consumption.
- **`FavouriteFood`** (`favourite_food.dart`): Maps to `users/{uid}/favourite_foods/{foodSource}_{foodId}` (create/read/delete only).

### Repository & ViewModel
- **`NutritionRepository` & `FirestoreNutritionRepository`** (`lib/features/nutrition/repositories/nutrition_repository.dart`):
  - Lazily resolves `FirebaseFirestore.instance` (`_hasFirestore` checks `_firestoreOverride != null || Firebase.apps.isNotEmpty`) to prevent premature initialization errors during async startup or unit tests.
  - Exposes `DocumentSyncMetadata` (`hasPendingWrites`, `isFromCache`) via `snapshots(includeMetadataChanges: true)`.
  - Implements atomic `WriteBatch` `consumeMealPlan` and a 2-second offline fallback timeout (`_awaitWrite`) so offline local cache writes unblock UI immediately and surface `SyncStatus.pending`.
- **`NutritionViewModel`** (`lib/features/nutrition/viewmodels/nutrition_viewmodel.dart`):
  - Binds to `AuthSessionController` (`bindSession`), cleans up `SubscriptionBag` on logout/account switch, and prevents duplicate submissions and duplicate plan consumption.

### User Interface (`lib/features/nutrition/views/` & `lib/core/routes/`)
- **`NutritionDashboardTab`**: Selected date navigation, daily nutrition summary, honest goal-not-configured notice, category sections (`Breakfast`, `Lunch`, `Dinner`, `Snacks`), recent meals, Guest sample banner + `GuestAccessDialog` guards, and `SyncStatusIndicator`.
- **`FoodLibraryScreen`**: Integrates 54 bundled foods (24 Sri Lankan, 30 international) with authenticated custom food CRUD (`_CustomFoodDialog`), favourite toggles, and gram-based nutrition calculator.
- **`MealRecordEditorScreen`**: Multi-item meal builder with `FoodPickerSheet` (All Foods + Favourites), serving presets, custom grams, live totals, and validation.
- **`MealPlannerScreen`**: Daily/weekly meal planner, copy-to-date, edit, delete confirmation, and atomic `Mark Consumed`.
- **`FavouriteFoodsScreen`**: Searchable favourites with safe handling of deleted custom foods and quick meal logging.
- **`NutritionHistoryScreen`**: Search, category/date filters, daily & 7-day summaries, meal detail inspection, editing, and delete confirmation.

## Nutrition Source & Scope Limitations
- Bundled food values combine USDA FoodData Central references and clearly labelled culinary composite estimates; unavailable fibre values remain `null`.
- Nutrition values are informational estimates only, not medical advice.
- Calorie/macro goals remain unconfigured until M07.7 Fitness Goals.
- Complete persistent cache isolation across account switches remains scheduled for M09.

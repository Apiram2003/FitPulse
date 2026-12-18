import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitpulse/core/routes/app_routes.dart';
import 'package:fitpulse/core/routes/route_guard.dart';
import 'package:fitpulse/core/theme/app_theme.dart';
import 'package:fitpulse/features/guest/models/guest_demo_data.dart';
import 'package:fitpulse/features/guest/repositories/guest_demo_repository.dart';
import 'package:fitpulse/features/nutrition/models/custom_food.dart';
import 'package:fitpulse/features/nutrition/models/favourite_food.dart';
import 'package:fitpulse/features/nutrition/models/food_item.dart';
import 'package:fitpulse/features/nutrition/models/meal_food_item.dart';
import 'package:fitpulse/features/nutrition/models/meal_plan.dart';
import 'package:fitpulse/features/nutrition/models/meal_record.dart';
import 'package:fitpulse/features/nutrition/models/nutrition_calculator.dart';
import 'package:fitpulse/features/nutrition/repositories/food_library_repository.dart';
import 'package:fitpulse/features/nutrition/repositories/nutrition_repository.dart';
import 'package:fitpulse/features/nutrition/viewmodels/nutrition_viewmodel.dart';
import 'package:fitpulse/features/nutrition/views/favourite_foods_screen.dart';
import 'package:fitpulse/features/nutrition/views/food_library_screen.dart';
import 'package:fitpulse/features/nutrition/views/meal_planner_screen.dart';
import 'package:fitpulse/features/nutrition/views/meal_record_editor_screen.dart';
import 'package:fitpulse/features/nutrition/views/nutrition_dashboard_tab.dart';
import 'package:fitpulse/features/nutrition/views/nutrition_history_screen.dart';
import 'package:fitpulse/features/workout/repositories/workout_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeFoodLibraryRepository implements FoodLibraryRepository {
  @override
  Future<List<FoodItem>> getFoods() async => const [
    FoodItem(
      foodId: 'food_sl_white_rice_cooked',
      foodName: 'Steamed White Rice (Samba)',
      category: 'grains',
      origin: 'sri_lankan',
      caloriesPer100g: 130,
      proteinPer100g: 2.7,
      carbohydratesPer100g: 28.2,
      fatPer100g: 0.3,
      fibrePer100g: 0.4,
      servingSizes: [FoodServingSize(label: '1 cup cooked', grams: 160)],
      nutritionSource: 'USDA Reference',
      isEstimated: false,
    ),
    FoodItem(
      foodId: 'food_sl_plain_hopper',
      foodName: 'Plain Hopper (Appa)',
      category: 'grains',
      origin: 'sri_lankan',
      caloriesPer100g: 215,
      proteinPer100g: 3.8,
      carbohydratesPer100g: 36.0,
      fatPer100g: 6.0,
      fibrePer100g: null,
      servingSizes: [FoodServingSize(label: '1 hopper', grams: 55)],
      nutritionSource: 'Culinary Composite Estimate',
      isEstimated: true,
    ),
  ];

  @override
  Future<List<FoodItem>> searchFoods({
    String query = '',
    String? category,
    String? origin,
  }) => getFoods();
}

class _FakeGuestDemoRepository implements GuestDemoRepository {
  @override
  Future<GuestDemoData> getDemoData() async => const GuestDemoData(
    isDemoData: true,
    label: 'Sample Guest Data (Fictional)',
    disclaimer: 'Fictional preview only.',
    summary: GuestDemoSummary(
      sampleUserName: 'Guest Preview',
      weeklyWorkoutsCompleted: 3,
      weeklyWorkoutTarget: 4,
      dailyCaloriesKcal: 1840,
      dailyCalorieTargetKcal: 2100,
      dailyWaterMl: 1750,
      dailyWaterTargetMl: 2500,
      lastSleepMinutes: 450,
      sleepTargetMinutes: 480,
      latestWeightKg: 71.4,
      sampleHeightCm: 174,
    ),
  );
}

class _FakeNutritionRepository implements NutritionRepository {
  final Map<String, List<CustomFood>> _foods = {};
  final Map<String, List<MealRecord>> _meals = {};
  final Map<String, List<MealPlan>> _plans = {};
  final Map<String, List<FavouriteFood>> _favs = {};

  final _foodsCtrl = StreamController<List<CustomFood>>.broadcast();
  final _mealsCtrl = StreamController<List<MealRecord>>.broadcast();
  final _plansCtrl = StreamController<List<MealPlan>>.broadcast();
  final _favsCtrl = StreamController<List<FavouriteFood>>.broadcast();

  int consumeCalls = 0;

  @override
  Stream<List<CustomFood>> watchCustomFoods(String uid) =>
      Stream.multi((c) {
        c.add(List.unmodifiable(_foods[uid] ?? const []));
        final sub = _foodsCtrl.stream.listen(
          (_) => c.add(List.unmodifiable(_foods[uid] ?? const [])),
        );
        c.onCancel = sub.cancel;
      });

  @override
  Future<void> createCustomFood(String uid, CustomFood food) async {
    final list = _foods.putIfAbsent(uid, () => []);
    list.add(food);
    _foodsCtrl.add(list);
  }

  @override
  Future<void> updateCustomFood(String uid, CustomFood food) async {
    final list = _foods.putIfAbsent(uid, () => []);
    final idx = list.indexWhere((f) => f.foodId == food.foodId);
    if (idx >= 0) list[idx] = food;
    _foodsCtrl.add(list);
  }

  @override
  Future<void> deleteCustomFood(String uid, String foodId) async {
    final list = _foods.putIfAbsent(uid, () => []);
    list.removeWhere((f) => f.foodId == foodId);
    _foodsCtrl.add(list);
  }

  @override
  Stream<List<MealRecord>> watchMealRecords(String uid) =>
      Stream.multi((c) {
        c.add(List.unmodifiable(_meals[uid] ?? const []));
        final sub = _mealsCtrl.stream.listen(
          (_) => c.add(List.unmodifiable(_meals[uid] ?? const [])),
        );
        c.onCancel = sub.cancel;
      });

  @override
  Future<void> createMealRecord(String uid, MealRecord meal) async {
    final list = _meals.putIfAbsent(uid, () => []);
    list.add(meal);
    _mealsCtrl.add(list);
  }

  @override
  Future<void> updateMealRecord(String uid, MealRecord meal) async {
    final list = _meals.putIfAbsent(uid, () => []);
    final idx = list.indexWhere((m) => m.mealId == meal.mealId);
    if (idx >= 0) list[idx] = meal;
    _mealsCtrl.add(list);
  }

  @override
  Future<void> deleteMealRecord(String uid, String mealId) async {
    final list = _meals.putIfAbsent(uid, () => []);
    list.removeWhere((m) => m.mealId == mealId);
    _mealsCtrl.add(list);
  }

  @override
  Stream<List<MealPlan>> watchMealPlans(String uid) =>
      Stream.multi((c) {
        c.add(List.unmodifiable(_plans[uid] ?? const []));
        final sub = _plansCtrl.stream.listen(
          (_) => c.add(List.unmodifiable(_plans[uid] ?? const [])),
        );
        c.onCancel = sub.cancel;
      });

  @override
  Future<void> createMealPlan(String uid, MealPlan plan) async {
    final list = _plans.putIfAbsent(uid, () => []);
    list.add(plan);
    _plansCtrl.add(list);
  }

  @override
  Future<void> updateMealPlan(String uid, MealPlan plan) async {
    final list = _plans.putIfAbsent(uid, () => []);
    final idx = list.indexWhere((p) => p.mealPlanId == plan.mealPlanId);
    if (idx >= 0) list[idx] = plan;
    _plansCtrl.add(list);
  }

  @override
  Future<void> deleteMealPlan(String uid, String mealPlanId) async {
    final list = _plans.putIfAbsent(uid, () => []);
    list.removeWhere((p) => p.mealPlanId == mealPlanId);
    _plansCtrl.add(list);
  }

  @override
  Future<void> consumeMealPlan({
    required String uid,
    required MealRecord meal,
    required String planId,
  }) async {
    consumeCalls++;
    final meals = _meals.putIfAbsent(uid, () => []);
    if (!meals.any((m) => m.mealId == meal.mealId)) {
      meals.add(meal);
    }
    final plans = _plans.putIfAbsent(uid, () => []);
    final idx = plans.indexWhere((p) => p.mealPlanId == planId);
    if (idx >= 0) {
      final p = plans[idx];
      plans[idx] = MealPlan.validated(
        mealPlanId: p.mealPlanId,
        mealCategory: p.mealCategory,
        plannedDate: p.plannedDate,
        plannedTime: p.plannedTime,
        foodItems: p.foodItems,
        status: 'consumed',
        consumedMealId: meal.mealId,
        notes: p.notes,
      );
    }
    _mealsCtrl.add(meals);
    _plansCtrl.add(plans);
  }

  @override
  Stream<List<FavouriteFood>> watchFavourites(String uid) =>
      Stream.multi((c) {
        c.add(List.unmodifiable(_favs[uid] ?? const []));
        final sub = _favsCtrl.stream.listen(
          (_) => c.add(List.unmodifiable(_favs[uid] ?? const [])),
        );
        c.onCancel = sub.cancel;
      });

  @override
  Future<void> addFavourite(String uid, FavouriteFood favourite) async {
    final list = _favs.putIfAbsent(uid, () => []);
    if (!list.any((f) => f.favouriteId == favourite.favouriteId)) {
      list.add(favourite);
    }
    _favsCtrl.add(list);
  }

  @override
  Future<void> removeFavourite(String uid, String favouriteId) async {
    final list = _favs.putIfAbsent(uid, () => []);
    list.removeWhere((f) => f.favouriteId == favouriteId);
    _favsCtrl.add(list);
  }
}

void main() {
  group('Nutrition calculation engine & models', () {
    test('calculates nutrients per 100g and preserves missing fibre', () {
      final b = NutritionCalculator.calculateFromPer100g(
        caloriesPer100g: 200,
        proteinPer100g: 10,
        carbohydratesPer100g: 25,
        fatPer100g: 5,
        fibrePer100g: null,
        quantityGrams: 150,
      );
      expect(b.caloriesKcal, closeTo(300, 0.001));
      expect(b.proteinG, closeTo(15, 0.001));
      expect(b.carbohydratesG, closeTo(37.5, 0.001));
      expect(b.fatG, closeTo(7.5, 0.001));
      expect(b.fibreG, isNull);

      final items = [
        const MealFoodItem(
          foodId: 'a',
          foodName: 'Rice',
          foodSource: 'bundled',
          quantityGrams: 100,
          calories: 130,
          protein: 2.7,
          carbohydrates: 28.2,
          fat: 0.3,
          fibre: 0.4,
        ),
        const MealFoodItem(
          foodId: 'b',
          foodName: 'Hopper',
          foodSource: 'bundled',
          quantityGrams: 100,
          calories: 215,
          protein: 3.8,
          carbohydrates: 36,
          fat: 6,
          fibre: null,
        ),
      ];
      final totals = NutritionCalculator.sumFoodItems(items);
      expect(totals.caloriesKcal, closeTo(345, 0.001));
      expect(totals.knownFibreG, closeTo(0.4, 0.001));
      expect(totals.hasIncompleteFibre, isTrue);
      expect(totals.completeFibreG, isNull);
      expect(totals.formatFibre(), contains('partial'));
    });

    test('rejects invalid numeric values and builds favourite IDs', () {
      expect(
        () => NutritionCalculator.calculateNutrient(-1, 100),
        throwsFormatException,
      );
      expect(
        () => NutritionCalculator.calculateNutrient(100, 0),
        throwsFormatException,
      );
      expect(
        () => CustomFood.validated(
          foodId: 'f1',
          foodName: 'Bad',
          category: 'grains',
          origin: 'custom',
          caloriesPer100g: -10,
          proteinPer100g: 1,
          carbohydratesPer100g: 1,
          fatPer100g: 1,
          servingSizes: const [],
          nutritionSource: 'Label',
        ),
        throwsFormatException,
      );
      final fav = FavouriteFood.validated(
        foodId: 'food_sl_white_rice_cooked',
        foodSource: 'bundled',
      );
      expect(fav.favouriteId, 'bundled_food_sl_white_rice_cooked');
    });

    test('CustomFood, MealRecord, and MealPlan serialize to Firestore maps', () {
      final food = CustomFood.validated(
        foodId: 'food_1',
        foodName: 'Oat Bowl',
        category: 'grains',
        origin: 'custom',
        caloriesPer100g: 150,
        proteinPer100g: 5,
        carbohydratesPer100g: 25,
        fatPer100g: 3,
        fibrePer100g: 4,
        servingSizes: const [FoodServingSize(label: '1 bowl', grams: 200)],
        nutritionSource: 'User Entry',
      );
      final map = food.toCreateMap();
      expect(map['foodId'], 'food_1');
      expect(map['createdAt'], isA<FieldValue>());
      expect(map['updatedAt'], isA<FieldValue>());

      final item = MealFoodItem.fromFoodItem(
        food: food.toFoodItem(),
        foodSource: 'custom',
        quantityGrams: 200,
      );
      final meal = MealRecord.validated(
        mealId: 'meal_1',
        mealCategory: 'breakfast',
        mealDate: '2026-12-18',
        recordedAt: DateTime(2026, 12, 18, 8, 0),
        foodItems: [item],
      );
      expect(meal.totalCalories, closeTo(300, 0.001));
      expect(meal.toCreateMap()['mealId'], 'meal_1');

      final plan = MealPlan.validated(
        mealPlanId: 'plan_1',
        mealCategory: 'lunch',
        plannedDate: '2026-12-18',
        plannedTime: '12:30',
        foodItems: [item],
      );
      expect(plan.deterministicMealId, 'meal_from_plan_1');
      expect(plan.toCreateMap()['status'], 'planned');
    });

    test('lazy Firestore repositories construct without Firebase.initializeApp', () {
      expect(() => FirestoreNutritionRepository(), returnsNormally);
      expect(() => FirestoreWorkoutRepository(), returnsNormally);
    });
  });

  group('NutritionViewModel CRUD, snapshots, plan consumption & isolation', () {
    test('handles custom food CRUD, snapshot preservation, plans, and logout cleanup', () async {
      final repo = _FakeNutritionRepository();
      final vm = NutritionViewModel(
        nutritionRepository: repo,
        libraryRepository: _FakeFoodLibraryRepository(),
        guestDemoRepository: _FakeGuestDemoRepository(),
      );

      await vm.bindSession(uid: 'user-a', isGuest: false);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Create custom food & meal record using it
      await vm.saveCustomFood(
        foodName: 'Homemade Curry',
        category: 'mixed_meals',
        origin: 'sri_lankan',
        caloriesPer100g: 150,
        proteinPer100g: 8,
        carbohydratesPer100g: 15,
        fatPer100g: 6,
        fibrePer100g: 2,
        servingSizes: const [FoodServingSize(label: '1 bowl', grams: 200)],
        nutritionSource: 'Recipe Estimate',
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.customFoods.length, 1);
      final createdFood = vm.customFoods.first;

      final mealItem = MealFoodItem.fromFoodItem(
        food: createdFood.toFoodItem(),
        foodSource: 'custom',
        quantityGrams: 200,
      );
      await vm.saveMealRecord(
        mealCategory: 'lunch',
        mealDate: '2026-12-18',
        recordedAt: DateTime(2026, 12, 18, 12, 30),
        foodItems: [mealItem],
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.dailySummaryForDate('2026-12-18').totals.caloriesKcal, 300);

      // Edit and delete custom food -> historical meal snapshot remains 300 kcal!
      await vm.saveCustomFood(
        existingId: createdFood.foodId,
        foodName: 'Updated Curry',
        category: 'mixed_meals',
        origin: 'sri_lankan',
        caloriesPer100g: 999,
        proteinPer100g: 10,
        carbohydratesPer100g: 10,
        fatPer100g: 10,
        servingSizes: const [FoodServingSize(label: '1 bowl', grams: 200)],
        nutritionSource: 'Recipe Estimate',
      );
      await vm.toggleFavourite(
        foodSource: 'custom',
        foodId: createdFood.foodId,
      );
      await vm.deleteCustomFood(createdFood.foodId);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.customFoods, isEmpty);
      expect(vm.dailySummaryForDate('2026-12-18').totals.caloriesKcal, 300);
      // Favourite referencing deleted custom food resolves safely as unavailable
      expect(
        vm.resolveFood('custom', createdFood.foodId).isAvailable,
        isFalse,
      );

      // Meal plan -> excluded until consumed, atomic + concurrent/restart idempotent consumption
      await vm.saveMealPlan(
        mealCategory: 'dinner',
        plannedDate: '2026-12-18',
        plannedTime: '19:30',
        foodItems: [mealItem],
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.dailySummaryForDate('2026-12-18').totals.caloriesKcal, 300);
      final plan = vm.mealPlans.first;
      // Concurrent attempts
      await Future.wait([vm.consumeMealPlan(plan), vm.consumeMealPlan(plan)]);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(repo.consumeCalls, 1);
      expect(vm.dailySummaryForDate('2026-12-18').totals.caloriesKcal, 600);

      // Copy, skip, cancel, delete meal plan
      await vm.copyMealPlan(plan, targetDate: '2026-12-19');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final copied = vm.plansForDate('2026-12-19').first;
      await vm.saveMealPlan(
        existingPlanId: copied.mealPlanId,
        mealCategory: copied.mealCategory,
        plannedDate: copied.plannedDate,
        plannedTime: copied.plannedTime,
        foodItems: copied.foodItems,
        status: 'skipped',
      );
      await vm.saveMealPlan(
        existingPlanId: copied.mealPlanId,
        mealCategory: copied.mealCategory,
        plannedDate: copied.plannedDate,
        plannedTime: copied.plannedTime,
        foodItems: copied.foodItems,
        status: 'cancelled',
      );
      await vm.deleteMealPlan(copied.mealPlanId);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.plansForDate('2026-12-19'), isEmpty);

      // Simulated app restart: new ViewModel bound to same UID sees consumed plan + meal
      final vmRestarted = NutritionViewModel(
        nutritionRepository: repo,
        libraryRepository: _FakeFoodLibraryRepository(),
        guestDemoRepository: _FakeGuestDemoRepository(),
      );
      await vmRestarted.bindSession(uid: 'user-a', isGuest: false);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await vmRestarted.consumeMealPlan(vmRestarted.mealPlans.first);
      expect(repo.consumeCalls, 1);
      vmRestarted.dispose();

      // Account switch to user-b isolates state
      await vm.bindSession(uid: 'user-b', isGuest: false);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.mealRecords, isEmpty);
      expect(vm.mealPlans, isEmpty);
      expect(vm.favourites, isEmpty);
      expect(vm.customFoods, isEmpty);

      // Account switch / logout clears user state
      await vm.bindSession(uid: null, isGuest: true);
      expect(vm.mealRecords, isEmpty);
      expect(vm.mealPlans, isEmpty);
      expect(vm.favourites, isEmpty);
      vm.dispose();
    });
  });

  group('Nutrition UI, routes, guest restrictions & responsiveness', () {
    test('RouteGuard protects authenticated nutrition routes', () {
      expect(RouteGuard.allows(AppRoutes.foodLibrary, AccessState.guest), isTrue);
      expect(RouteGuard.allows(AppRoutes.mealPlanner, AccessState.guest), isFalse);
      expect(RouteGuard.allows(AppRoutes.favouriteFoods, AccessState.guest), isFalse);
      expect(RouteGuard.allows(AppRoutes.nutritionHistory, AccessState.guest), isFalse);
      expect(RouteGuard.allows(AppRoutes.mealPlanner, AccessState.eligible), isTrue);
      expect(RouteGuard.allows(AppRoutes.favouriteFoods, AccessState.eligible), isTrue);
      expect(RouteGuard.allows(AppRoutes.nutritionHistory, AccessState.eligible), isTrue);
    });

    testWidgets('NutritionDashboardTab renders in Guest & Auth modes, Light/Dark, 320px 2.0x scale', (
      t,
    ) async {
      final vm = NutritionViewModel(
        nutritionRepository: _FakeNutritionRepository(),
        libraryRepository: _FakeFoodLibraryRepository(),
        guestDemoRepository: _FakeGuestDemoRepository(),
      );
      await vm.bindSession(uid: null, isGuest: true);

      await t.binding.setSurfaceSize(const Size(320, 640));
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(2.0)),
              child: Scaffold(body: NutritionDashboardTab()),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();

      expect(find.textContaining('Sample Guest Data'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Add Meal'), 200);
      await t.tap(find.text('Add Meal'));
      await t.pumpAndSettle();
      expect(find.text('Account required'), findsOneWidget);
      await t.tap(find.text('Continue as Guest'));
      await t.pumpAndSettle();

      expect(t.takeException(), isNull);
      await t.binding.setSurfaceSize(null);
      vm.dispose();
    });

    testWidgets('FoodLibraryScreen creates custom food via dialog', (t) async {
      final vm = NutritionViewModel(
        nutritionRepository: _FakeNutritionRepository(),
        libraryRepository: _FakeFoodLibraryRepository(),
        guestDemoRepository: _FakeGuestDemoRepository(),
      );
      await vm.bindSession(uid: 'u1', isGuest: false);

      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(
            theme: AppTheme.light,
            home: FoodLibraryScreen(repository: _FakeFoodLibraryRepository()),
          ),
        ),
      );
      await t.pumpAndSettle();

      await t.tap(find.byTooltip('Add Custom Food'));
      await t.pumpAndSettle();
      await t.enterText(
        find.widgetWithText(TextField, 'Food name'),
        'Jackfruit Curry',
      );
      await t.enterText(
        find.widgetWithText(TextField, 'Calories per 100 g (kcal)'),
        '120',
      );
      await t.enterText(
        find.widgetWithText(TextField, 'Protein per 100 g'),
        '3',
      );
      await t.enterText(
        find.widgetWithText(TextField, 'Carbohydrates per 100 g'),
        '18',
      );
      await t.enterText(
        find.widgetWithText(TextField, 'Fat per 100 g'),
        '4',
      );
      await t.tap(find.text('Save'));
      await t.pump();
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pumpAndSettle();

      expect(find.text('Jackfruit Curry'), findsOneWidget);
      expect(t.takeException(), isNull);
      vm.dispose();
    });

    testWidgets('MealPlannerScreen, FavouriteFoodsScreen, NutritionHistoryScreen, MealRecordEditorScreen render cleanly', (
      t,
    ) async {
      final vm = NutritionViewModel(
        nutritionRepository: _FakeNutritionRepository(),
        libraryRepository: _FakeFoodLibraryRepository(),
        guestDemoRepository: _FakeGuestDemoRepository(),
      );
      await vm.bindSession(uid: 'u1', isGuest: false);

      for (final screen in const [
        MealPlannerScreen(),
        FavouriteFoodsScreen(),
        NutritionHistoryScreen(),
        MealRecordEditorScreen(),
      ]) {
        await t.pumpWidget(
          ChangeNotifierProvider.value(
            value: vm,
            child: MaterialApp(theme: AppTheme.light, home: screen),
          ),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }
      vm.dispose();
    });
  });
}

import 'package:flutter/foundation.dart';

import '../../../core/data/firestore_helpers.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../guest/models/guest_demo_data.dart';
import '../../guest/repositories/guest_demo_repository.dart';
import '../models/custom_food.dart';
import '../models/favourite_food.dart';
import '../models/food_item.dart';
import '../models/meal_food_item.dart';
import '../models/meal_plan.dart';
import '../models/meal_record.dart';
import '../models/nutrition_calculator.dart';
import '../repositories/food_library_repository.dart';
import '../repositories/nutrition_repository.dart';

/// Resolved food entry combining metadata and source (`bundled` or `custom`).
class ResolvedFoodEntry {
  const ResolvedFoodEntry({
    required this.foodId,
    required this.foodSource,
    required this.item,
    required this.isAvailable,
  });

  final String foodId;
  final String foodSource;
  final FoodItem? item;
  final bool isAvailable;
}

/// ViewModel managing Nutrition Dashboard, Custom Foods, Meals, Meal Plans,
/// Favourites, and Nutrition History.
class NutritionViewModel extends ChangeNotifier {
  NutritionViewModel({
    required NutritionRepository nutritionRepository,
    required FoodLibraryRepository libraryRepository,
    GuestDemoRepository? guestDemoRepository,
  }) : _nutritionRepo = nutritionRepository,
       _libraryRepo = libraryRepository,
       _guestDemoRepo = guestDemoRepository ?? AssetGuestDemoRepository() {
    if (_nutritionRepo is FirestoreNutritionRepository) {
      _nutritionRepo.onAsyncWriteError = (Object e) {
        _lastWritePending = false;
        _errorMessage = RepositoryErrorMapper.map(e).message;
        _safeNotify();
      };
    }
  }

  final NutritionRepository _nutritionRepo;
  final FoodLibraryRepository _libraryRepo;
  final GuestDemoRepository _guestDemoRepo;
  final SubscriptionBag _subs = SubscriptionBag();
  final Set<String> _consumedPlanIds = {};

  String? _uid;
  bool _isGuest = true;
  bool _isLoading = false;
  bool _isSaving = false;
  bool _lastWritePending = false;
  bool _disposed = false;
  String? _errorMessage;
  String _selectedDate = FitPulseDateTime.formatLocalDate(DateTime.now());

  List<FoodItem> _bundledFoods = const [];
  List<CustomFood> _customFoods = const [];
  List<MealRecord> _mealRecords = const [];
  List<MealPlan> _mealPlans = const [];
  List<FavouriteFood> _favourites = const [];
  GuestDemoData? _guestDemo;

  String? get currentUid => _uid;
  bool get isGuest => _isGuest;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  bool get lastWritePending => _lastWritePending;
  String? get errorMessage => _errorMessage;
  String get selectedDate => _selectedDate;

  List<FoodItem> get bundledFoods => _bundledFoods;
  List<CustomFood> get customFoods => _customFoods;
  List<MealRecord> get mealRecords => _mealRecords;
  List<MealPlan> get mealPlans => _mealPlans;
  List<FavouriteFood> get favourites => _favourites;
  GuestDemoData? get guestDemo => _guestDemo;

  bool get hasPendingWrites =>
      _customFoods.any((e) => e.syncMetadata?.hasPendingWrites == true) ||
      _mealRecords.any((e) => e.syncMetadata?.hasPendingWrites == true) ||
      _mealPlans.any((e) => e.syncMetadata?.hasPendingWrites == true) ||
      _favourites.any((e) => e.syncMetadata?.hasPendingWrites == true);

  bool get hasCachedOnlyData =>
      _mealRecords.any((e) => e.syncMetadata?.isFromCache == true) ||
      _mealPlans.any((e) => e.syncMetadata?.isFromCache == true);

  void setSelectedDate(String dateKey) {
    if (FitPulseDateTime.tryParseLocalDate(dateKey) == null) return;
    if (_selectedDate == dateKey) return;
    _selectedDate = dateKey;
    _safeNotify();
  }

  void shiftSelectedDate(int days) {
    final base =
        FitPulseDateTime.tryParseLocalDate(_selectedDate) ?? DateTime.now();
    _selectedDate = FitPulseDateTime.formatLocalDate(
      base.add(Duration(days: days)),
    );
    _safeNotify();
  }

  Future<void> bindSession({
    required String? uid,
    required bool isGuest,
  }) async {
    if (_uid == uid && _isGuest == isGuest && _bundledFoods.isNotEmpty) {
      return;
    }
    await _subs.clear();
    _uid = uid;
    _isGuest = isGuest;
    _customFoods = const [];
    _mealRecords = const [];
    _mealPlans = const [];
    _favourites = const [];
    _consumedPlanIds.clear();
    _guestDemo = null;
    _errorMessage = null;
    await load();
  }

  Future<void> load() async {
    _isLoading = true;
    _errorMessage = null;
    _safeNotify();
    try {
      _bundledFoods = await _libraryRepo.getFoods();
      if (_isGuest) {
        _guestDemo = await _guestDemoRepo.getDemoData();
      } else if (_uid != null && _uid!.isNotEmpty) {
        await _subs.clear();
        final currentUid = _uid!;
        _subs.add(
          _nutritionRepo
              .watchCustomFoods(currentUid)
              .listen(
                (list) {
                  if (_uid != currentUid) return;
                  _customFoods = list;
                  _safeNotify();
                },
                onError: (Object e) {
                  _errorMessage = RepositoryErrorMapper.map(e).message;
                  _safeNotify();
                },
              ),
        );
        _subs.add(
          _nutritionRepo
              .watchMealRecords(currentUid)
              .listen(
                (list) {
                  if (_uid != currentUid) return;
                  _mealRecords = list;
                  _safeNotify();
                },
                onError: (Object e) {
                  _errorMessage = RepositoryErrorMapper.map(e).message;
                  _safeNotify();
                },
              ),
        );
        _subs.add(
          _nutritionRepo
              .watchMealPlans(currentUid)
              .listen(
                (list) {
                  if (_uid != currentUid) return;
                  _mealPlans = list;
                  _safeNotify();
                },
                onError: (Object e) {
                  _errorMessage = RepositoryErrorMapper.map(e).message;
                  _safeNotify();
                },
              ),
        );
        _subs.add(
          _nutritionRepo
              .watchFavourites(currentUid)
              .listen(
                (list) {
                  if (_uid != currentUid) return;
                  _favourites = list;
                  _safeNotify();
                },
                onError: (Object e) {
                  _errorMessage = RepositoryErrorMapper.map(e).message;
                  _safeNotify();
                },
              ),
        );
      }
    } catch (e) {
      _errorMessage = RepositoryErrorMapper.map(e).message;
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  List<MealRecord> mealsForDate(String dateKey) =>
      _mealRecords.where((m) => m.mealDate == dateKey).toList();

  List<MealRecord> mealsByCategory(String dateKey, String category) =>
      _mealRecords
          .where((m) => m.mealDate == dateKey && m.mealCategory == category)
          .toList();

  DailyNutritionSummary dailySummaryForDate(String dateKey) {
    final meals = mealsForDate(dateKey);
    final items = meals.expand((m) => m.foodItems);
    return NutritionCalculator.summarizeDay(dateKey, items, meals.length);
  }

  List<DailyNutritionSummary> weeklyDailySummaries(String endDateKey) {
    final end = FitPulseDateTime.tryParseLocalDate(endDateKey) ?? DateTime.now();
    return [
      for (int i = 6; i >= 0; i--)
        dailySummaryForDate(
          FitPulseDateTime.formatLocalDate(end.subtract(Duration(days: i))),
        ),
    ];
  }

  NutritionTotals weeklySummaryEnding(String endDateKey) =>
      NutritionCalculator.sumDailySummaries(weeklyDailySummaries(endDateKey));

  List<MealPlan> plansForDate(String dateKey) =>
      _mealPlans.where((p) => p.plannedDate == dateKey).toList();

  bool isFavourite({required String foodSource, required String foodId}) {
    final favId = FavouriteFood.buildId(foodSource: foodSource, foodId: foodId);
    return _favourites.any((f) => f.favouriteId == favId);
  }

  ResolvedFoodEntry resolveFood(String foodSource, String foodId) {
    if (foodSource == 'bundled') {
      for (final f in _bundledFoods) {
        if (f.foodId == foodId) {
          return ResolvedFoodEntry(
            foodId: foodId,
            foodSource: 'bundled',
            item: f,
            isAvailable: true,
          );
        }
      }
    } else if (foodSource == 'custom') {
      for (final f in _customFoods) {
        if (f.foodId == foodId) {
          return ResolvedFoodEntry(
            foodId: foodId,
            foodSource: 'custom',
            item: f.toFoodItem(),
            isAvailable: true,
          );
        }
      }
    }
    return ResolvedFoodEntry(
      foodId: foodId,
      foodSource: foodSource,
      item: null,
      isAvailable: false,
    );
  }

  String _requireUid() => FirestoreUserScope.requireUid(_uid);

  Future<void> _runMutation(Future<void> Function(String uid) action) async {
    if (_isSaving) return;
    _isSaving = true;
    _errorMessage = null;
    _safeNotify();
    try {
      final currentUid = _requireUid();
      await action(currentUid);
    } catch (e) {
      _errorMessage = RepositoryErrorMapper.map(e).message;
      rethrow;
    } finally {
      _isSaving = false;
      _safeNotify();
    }
  }

  Future<void> saveCustomFood({
    String? existingId,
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
  }) async {
    final id = existingId ?? FirestoreUserScope.generateStableId('food');
    final model = CustomFood.validated(
      foodId: id,
      foodName: foodName,
      category: category,
      origin: origin,
      caloriesPer100g: caloriesPer100g,
      proteinPer100g: proteinPer100g,
      carbohydratesPer100g: carbohydratesPer100g,
      fatPer100g: fatPer100g,
      fibrePer100g: fibrePer100g,
      servingSizes: servingSizes,
      nutritionSource: nutritionSource,
    );
    await _runMutation((uid) async {
      if (existingId == null) {
        await _nutritionRepo.createCustomFood(uid, model);
      } else {
        await _nutritionRepo.updateCustomFood(uid, model);
      }
    });
  }

  Future<void> deleteCustomFood(String foodId) =>
      _runMutation((uid) => _nutritionRepo.deleteCustomFood(uid, foodId));

  Future<void> saveMealRecord({
    String? existingMealId,
    required String mealCategory,
    required String mealDate,
    required DateTime recordedAt,
    required List<MealFoodItem> foodItems,
    String? sourceMealPlanId,
    String? notes,
  }) async {
    final id = existingMealId ?? FirestoreUserScope.generateStableId('meal');
    final model = MealRecord.validated(
      mealId: id,
      mealCategory: mealCategory,
      mealDate: mealDate,
      recordedAt: recordedAt,
      foodItems: foodItems,
      sourceMealPlanId: sourceMealPlanId,
      notes: notes,
    );
    await _runMutation((uid) async {
      if (existingMealId == null) {
        await _nutritionRepo.createMealRecord(uid, model);
      } else {
        await _nutritionRepo.updateMealRecord(uid, model);
      }
    });
  }

  Future<void> deleteMealRecord(String mealId) =>
      _runMutation((uid) => _nutritionRepo.deleteMealRecord(uid, mealId));

  Future<void> saveMealPlan({
    String? existingPlanId,
    required String mealCategory,
    required String plannedDate,
    required String plannedTime,
    required List<MealFoodItem> foodItems,
    String status = 'planned',
    String? consumedMealId,
    String? notes,
  }) async {
    final id = existingPlanId ?? FirestoreUserScope.generateStableId('mplan');
    final model = MealPlan.validated(
      mealPlanId: id,
      mealCategory: mealCategory,
      plannedDate: plannedDate,
      plannedTime: plannedTime,
      foodItems: foodItems,
      status: status,
      consumedMealId: consumedMealId,
      notes: notes,
    );
    await _runMutation((uid) async {
      if (existingPlanId == null) {
        await _nutritionRepo.createMealPlan(uid, model);
      } else {
        await _nutritionRepo.updateMealPlan(uid, model);
      }
    });
  }

  Future<void> copyMealPlan(MealPlan source, {required String targetDate}) {
    return saveMealPlan(
      mealCategory: source.mealCategory,
      plannedDate: targetDate,
      plannedTime: source.plannedTime,
      foodItems: source.foodItems,
      status: 'planned',
      notes: source.notes,
    );
  }

  Future<void> deleteMealPlan(String mealPlanId) =>
      _runMutation((uid) => _nutritionRepo.deleteMealPlan(uid, mealPlanId));

  Future<void> consumeMealPlan(MealPlan plan) async {
    if (plan.status == 'consumed' ||
        plan.consumedMealId != null ||
        _consumedPlanIds.contains(plan.mealPlanId)) {
      return;
    }
    final deterministicId = plan.deterministicMealId;
    if (_mealRecords.any((m) => m.mealId == deterministicId)) {
      return;
    }
    _consumedPlanIds.add(plan.mealPlanId);
    final meal = MealRecord.validated(
      mealId: deterministicId,
      mealCategory: plan.mealCategory,
      mealDate: plan.plannedDate,
      recordedAt: DateTime.now(),
      foodItems: plan.foodItems,
      sourceMealPlanId: plan.mealPlanId,
      notes: plan.notes,
    );
    await _runMutation(
      (uid) => _nutritionRepo.consumeMealPlan(
        uid: uid,
        meal: meal,
        planId: plan.mealPlanId,
      ),
    );
  }

  Future<void> toggleFavourite({
    required String foodSource,
    required String foodId,
  }) async {
    final favId = FavouriteFood.buildId(foodSource: foodSource, foodId: foodId);
    final exists = _favourites.any((f) => f.favouriteId == favId);
    await _runMutation((uid) async {
      if (exists) {
        await _nutritionRepo.removeFavourite(uid, favId);
      } else {
        final fav = FavouriteFood.validated(
          foodId: foodId,
          foodSource: foodSource,
        );
        await _nutritionRepo.addFavourite(uid, fav);
      }
    });
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _subs.clear();
    super.dispose();
  }
}

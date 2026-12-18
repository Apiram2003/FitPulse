import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../core/data/firestore_helpers.dart';
import '../models/custom_food.dart';
import '../models/favourite_food.dart';
import '../models/meal_plan.dart';
import '../models/meal_record.dart';

/// UID-scoped repository contract for M07.3 Nutrition Management.
abstract class NutritionRepository {
  Stream<List<CustomFood>> watchCustomFoods(String uid);
  Future<void> createCustomFood(String uid, CustomFood food);
  Future<void> updateCustomFood(String uid, CustomFood food);
  Future<void> deleteCustomFood(String uid, String foodId);

  Stream<List<MealRecord>> watchMealRecords(String uid);
  Future<void> createMealRecord(String uid, MealRecord meal);
  Future<void> updateMealRecord(String uid, MealRecord meal);
  Future<void> deleteMealRecord(String uid, String mealId);

  Stream<List<MealPlan>> watchMealPlans(String uid);
  Future<void> createMealPlan(String uid, MealPlan plan);
  Future<void> updateMealPlan(String uid, MealPlan plan);
  Future<void> deleteMealPlan(String uid, String mealPlanId);

  /// Atomically creates [meal] (with deterministic ID) and marks [planId]
  /// consumed with `consumedMealId == meal.mealId`.
  Future<void> consumeMealPlan({
    required String uid,
    required MealRecord meal,
    required String planId,
  });

  Stream<List<FavouriteFood>> watchFavourites(String uid);
  Future<void> addFavourite(String uid, FavouriteFood favourite);
  Future<void> removeFavourite(String uid, String favouriteId);
}

class FirestoreNutritionRepository implements NutritionRepository {
  FirestoreNutritionRepository({FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;
  bool get _hasFirestore =>
      _firestoreOverride != null || Firebase.apps.isNotEmpty;
  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _customFoodsCol(String uid) =>
      FirestoreUserScope.userSubcollection(_firestore, uid, 'custom_foods');

  CollectionReference<Map<String, dynamic>> _mealRecordsCol(String uid) =>
      FirestoreUserScope.userSubcollection(_firestore, uid, 'meal_records');

  CollectionReference<Map<String, dynamic>> _mealPlansCol(String uid) =>
      FirestoreUserScope.userSubcollection(_firestore, uid, 'meal_plans');

  CollectionReference<Map<String, dynamic>> _favouritesCol(String uid) =>
      FirestoreUserScope.userSubcollection(_firestore, uid, 'favourite_foods');

  @override
  Stream<List<CustomFood>> watchCustomFoods(String uid) {
    if (!_hasFirestore) return Stream.value(const []);
    return _customFoodsCol(uid)
        .orderBy('foodName')
        .snapshots(includeMetadataChanges: true)
        .map((snap) => snap.docs.map(CustomFood.fromFirestore).toList());
  }

  static const Duration _offlineFallbackTimeout = Duration(seconds: 2);

  Future<void> _awaitWrite(Future<void> write) async {
    await write.timeout(_offlineFallbackTimeout, onTimeout: () {});
  }

  @override
  Future<void> createCustomFood(String uid, CustomFood food) async {
    try {
      await _awaitWrite(
        _customFoodsCol(uid).doc(food.foodId).set(food.toCreateMap()),
      );
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> updateCustomFood(String uid, CustomFood food) async {
    try {
      await _awaitWrite(
        _customFoodsCol(uid).doc(food.foodId).update(food.toUpdateMap()),
      );
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> deleteCustomFood(String uid, String foodId) async {
    try {
      await _awaitWrite(_customFoodsCol(uid).doc(foodId).delete());
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Stream<List<MealRecord>> watchMealRecords(String uid) {
    if (!_hasFirestore) return Stream.value(const []);
    return _mealRecordsCol(uid)
        .orderBy('mealDate', descending: true)
        .snapshots(includeMetadataChanges: true)
        .map((snap) => snap.docs.map(MealRecord.fromFirestore).toList());
  }

  @override
  Future<void> createMealRecord(String uid, MealRecord meal) async {
    try {
      await _awaitWrite(
        _mealRecordsCol(uid).doc(meal.mealId).set(meal.toCreateMap()),
      );
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> updateMealRecord(String uid, MealRecord meal) async {
    try {
      await _awaitWrite(
        _mealRecordsCol(uid).doc(meal.mealId).update(meal.toUpdateMap()),
      );
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> deleteMealRecord(String uid, String mealId) async {
    try {
      await _awaitWrite(_mealRecordsCol(uid).doc(mealId).delete());
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Stream<List<MealPlan>> watchMealPlans(String uid) {
    if (!_hasFirestore) return Stream.value(const []);
    return _mealPlansCol(uid)
        .orderBy('plannedDate', descending: false)
        .snapshots(includeMetadataChanges: true)
        .map((snap) => snap.docs.map(MealPlan.fromFirestore).toList());
  }

  @override
  Future<void> createMealPlan(String uid, MealPlan plan) async {
    try {
      await _awaitWrite(
        _mealPlansCol(uid).doc(plan.mealPlanId).set(plan.toCreateMap()),
      );
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> updateMealPlan(String uid, MealPlan plan) async {
    try {
      await _awaitWrite(
        _mealPlansCol(uid).doc(plan.mealPlanId).update(plan.toUpdateMap()),
      );
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> deleteMealPlan(String uid, String mealPlanId) async {
    try {
      await _awaitWrite(_mealPlansCol(uid).doc(mealPlanId).delete());
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> consumeMealPlan({
    required String uid,
    required MealRecord meal,
    required String planId,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.set(_mealRecordsCol(uid).doc(meal.mealId), meal.toCreateMap());
      batch.update(_mealPlansCol(uid).doc(planId), {
        'status': 'consumed',
        'consumedMealId': meal.mealId,
        ...FirestoreUserScope.auditUpdateTimestamp(),
      });
      await _awaitWrite(batch.commit());
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Stream<List<FavouriteFood>> watchFavourites(String uid) {
    if (!_hasFirestore) return Stream.value(const []);
    return _favouritesCol(uid)
        .orderBy('createdAt', descending: true)
        .snapshots(includeMetadataChanges: true)
        .map((snap) => snap.docs.map(FavouriteFood.fromFirestore).toList());
  }

  @override
  Future<void> addFavourite(String uid, FavouriteFood favourite) async {
    try {
      await _favouritesCol(
        uid,
      ).doc(favourite.favouriteId).set(favourite.toCreateMap());
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<void> removeFavourite(String uid, String favouriteId) async {
    try {
      await _favouritesCol(uid).doc(favouriteId).delete();
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }
}

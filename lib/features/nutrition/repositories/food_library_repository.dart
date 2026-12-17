import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../core/data/firestore_helpers.dart';
import '../models/food_item.dart';

abstract class FoodLibraryRepository {
  Future<List<FoodItem>> getFoods();
  Future<List<FoodItem>> searchFoods({
    String query = '',
    String? category,
    String? origin,
  });
}

class AssetFoodLibraryRepository implements FoodLibraryRepository {
  AssetFoodLibraryRepository({
    AssetBundle? bundle,
    this.assetPath = 'assets/data/food_library.json',
  }) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final String assetPath;

  List<FoodItem>? _cachedFoods;

  @override
  Future<List<FoodItem>> getFoods() async {
    if (_cachedFoods != null) return _cachedFoods!;
    try {
      final raw = await _bundle.loadString(assetPath);
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final list = (decoded['foods'] as List<dynamic>? ?? []);
      final seenIds = <String>{};
      final items = <FoodItem>[];
      for (final entry in list) {
        final item = FoodItem.fromJson(entry as Map<String, dynamic>);
        if (!seenIds.add(item.foodId)) {
          throw FormatException('Duplicate foodId: ${item.foodId}');
        }
        items.add(item);
      }
      _cachedFoods = List.unmodifiable(items);
      return _cachedFoods!;
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<List<FoodItem>> searchFoods({
    String query = '',
    String? category,
    String? origin,
  }) async {
    final all = await getFoods();
    final q = query.trim().toLowerCase();
    return all.where((f) {
      if (category != null && category.isNotEmpty && f.category != category) {
        return false;
      }
      if (origin != null && origin.isNotEmpty && f.origin != origin) {
        return false;
      }
      if (q.isNotEmpty) {
        return f.foodName.toLowerCase().contains(q) ||
            f.category.toLowerCase().contains(q) ||
            f.origin.toLowerCase().contains(q);
      }
      return true;
    }).toList();
  }
}

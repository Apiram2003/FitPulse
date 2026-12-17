import 'package:flutter/foundation.dart';

import '../../../core/data/firestore_helpers.dart';
import '../models/food_item.dart';
import '../repositories/food_library_repository.dart';

class FoodLibraryViewModel extends ChangeNotifier {
  FoodLibraryViewModel(this._repository);

  final FoodLibraryRepository _repository;

  bool _isLoading = false;
  String? _errorMessage;
  List<FoodItem> _allFoods = const [];
  List<FoodItem> _filteredFoods = const [];
  String _query = '';
  String? _selectedCategory;
  String? _selectedOrigin;
  bool _disposed = false;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<FoodItem> get foods => _filteredFoods;
  String get query => _query;
  String? get selectedCategory => _selectedCategory;
  String? get selectedOrigin => _selectedOrigin;

  List<String> get availableCategories {
    final set = _allFoods.map((f) => f.category).toSet().toList()..sort();
    return set;
  }

  Future<void> load() async {
    _isLoading = true;
    _errorMessage = null;
    _safeNotify();
    try {
      _allFoods = await _repository.getFoods();
      await _applyFilters();
    } catch (e) {
      _errorMessage = RepositoryErrorMapper.map(e).message;
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  Future<void> setQuery(String value) async {
    _query = value;
    await _applyFilters();
  }

  Future<void> setCategory(String? category) async {
    _selectedCategory = category;
    await _applyFilters();
  }

  Future<void> setOrigin(String? origin) async {
    _selectedOrigin = origin;
    await _applyFilters();
  }

  Future<void> clearFilters() async {
    _query = '';
    _selectedCategory = null;
    _selectedOrigin = null;
    await _applyFilters();
  }

  Future<void> _applyFilters() async {
    _filteredFoods = await _repository.searchFoods(
      query: _query,
      category: _selectedCategory,
      origin: _selectedOrigin,
    );
    _safeNotify();
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

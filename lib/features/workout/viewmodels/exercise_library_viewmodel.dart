import 'package:flutter/foundation.dart';

import '../../../core/data/firestore_helpers.dart';
import '../models/exercise_item.dart';
import '../repositories/exercise_library_repository.dart';

class ExerciseLibraryViewModel extends ChangeNotifier {
  ExerciseLibraryViewModel(this._repository);

  final ExerciseLibraryRepository _repository;

  bool _isLoading = false;
  String? _errorMessage;
  List<ExerciseItem> _allExercises = const [];
  List<ExerciseItem> _filteredExercises = const [];
  String _query = '';
  String? _selectedMuscleGroup;
  String? _selectedTrackingType;
  bool _disposed = false;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<ExerciseItem> get exercises => _filteredExercises;
  String get query => _query;
  String? get selectedMuscleGroup => _selectedMuscleGroup;
  String? get selectedTrackingType => _selectedTrackingType;

  List<String> get availableMuscleGroups {
    final set = _allExercises.map((e) => e.muscleGroup).toSet().toList()
      ..sort();
    return set;
  }

  Future<void> load() async {
    _isLoading = true;
    _errorMessage = null;
    _safeNotify();
    try {
      _allExercises = await _repository.getExercises();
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

  Future<void> setMuscleGroup(String? group) async {
    _selectedMuscleGroup = group;
    await _applyFilters();
  }

  Future<void> setTrackingType(String? trackingType) async {
    _selectedTrackingType = trackingType;
    await _applyFilters();
  }

  Future<void> clearFilters() async {
    _query = '';
    _selectedMuscleGroup = null;
    _selectedTrackingType = null;
    await _applyFilters();
  }

  Future<void> _applyFilters() async {
    _filteredExercises = await _repository.searchExercises(
      query: _query,
      muscleGroup: _selectedMuscleGroup,
      trackingType: _selectedTrackingType,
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

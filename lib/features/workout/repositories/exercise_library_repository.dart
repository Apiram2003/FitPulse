import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../core/data/firestore_helpers.dart';
import '../models/exercise_item.dart';

abstract class ExerciseLibraryRepository {
  Future<List<ExerciseItem>> getExercises();
  Future<List<WorkoutTemplate>> getWorkoutTemplates();
  Future<List<ExerciseItem>> searchExercises({
    String query = '',
    String? muscleGroup,
    String? trackingType,
    String? difficulty,
  });
}

class AssetExerciseLibraryRepository implements ExerciseLibraryRepository {
  AssetExerciseLibraryRepository({
    AssetBundle? bundle,
    this.exerciseAssetPath = 'assets/data/exercise_library.json',
    this.templateAssetPath = 'assets/data/workout_templates.json',
  }) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final String exerciseAssetPath;
  final String templateAssetPath;

  List<ExerciseItem>? _cachedExercises;
  List<WorkoutTemplate>? _cachedTemplates;

  @override
  Future<List<ExerciseItem>> getExercises() async {
    if (_cachedExercises != null) return _cachedExercises!;
    try {
      final raw = await _bundle.loadString(exerciseAssetPath);
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final list = (decoded['exercises'] as List<dynamic>? ?? []);
      final seenIds = <String>{};
      final items = <ExerciseItem>[];
      for (final entry in list) {
        final item = ExerciseItem.fromJson(entry as Map<String, dynamic>);
        if (!seenIds.add(item.exerciseId)) {
          throw FormatException('Duplicate exerciseId: ${item.exerciseId}');
        }
        items.add(item);
      }
      _cachedExercises = List.unmodifiable(items);
      return _cachedExercises!;
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<List<WorkoutTemplate>> getWorkoutTemplates() async {
    if (_cachedTemplates != null) return _cachedTemplates!;
    try {
      final exercises = await getExercises();
      final validIds = exercises.map((e) => e.exerciseId).toSet();
      final raw = await _bundle.loadString(templateAssetPath);
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final list = (decoded['templates'] as List<dynamic>? ?? []);
      final seenIds = <String>{};
      final templates = <WorkoutTemplate>[];
      for (final entry in list) {
        final tpl = WorkoutTemplate.fromJson(entry as Map<String, dynamic>);
        if (!seenIds.add(tpl.templateId)) {
          throw FormatException('Duplicate templateId: ${tpl.templateId}');
        }
        for (final ex in tpl.exercises) {
          if (!validIds.contains(ex.exerciseId)) {
            throw FormatException(
              'Template ${tpl.templateId} references unknown exerciseId ${ex.exerciseId}',
            );
          }
        }
        templates.add(tpl);
      }
      _cachedTemplates = List.unmodifiable(templates);
      return _cachedTemplates!;
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<List<ExerciseItem>> searchExercises({
    String query = '',
    String? muscleGroup,
    String? trackingType,
    String? difficulty,
  }) async {
    final all = await getExercises();
    final q = query.trim().toLowerCase();
    return all.where((e) {
      if (muscleGroup != null &&
          muscleGroup.isNotEmpty &&
          e.muscleGroup != muscleGroup) {
        return false;
      }
      if (trackingType != null &&
          trackingType.isNotEmpty &&
          e.trackingType != trackingType) {
        return false;
      }
      if (difficulty != null &&
          difficulty.isNotEmpty &&
          e.difficulty != difficulty) {
        return false;
      }
      if (q.isNotEmpty) {
        final matchesName = e.name.toLowerCase().contains(q);
        final matchesMuscle = e.muscleGroup.toLowerCase().contains(q);
        final matchesEquip = e.equipment.toLowerCase().contains(q);
        return matchesName || matchesMuscle || matchesEquip;
      }
      return true;
    }).toList();
  }
}

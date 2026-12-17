import 'package:fitpulse/app.dart';
import 'package:fitpulse/core/routes/app_routes.dart';
import 'package:fitpulse/core/routes/route_guard.dart';
import 'package:fitpulse/core/theme/app_theme.dart';
import 'package:fitpulse/features/guest/repositories/guest_demo_repository.dart';
import 'package:fitpulse/features/nutrition/models/food_item.dart';
import 'package:fitpulse/features/nutrition/repositories/food_library_repository.dart';
import 'package:fitpulse/features/nutrition/views/food_library_screen.dart';
import 'package:fitpulse/features/workout/models/exercise_item.dart';
import 'package:fitpulse/features/workout/repositories/exercise_library_repository.dart';
import 'package:fitpulse/features/workout/views/exercise_library_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FailingExerciseRepo implements ExerciseLibraryRepository {
  @override
  Future<List<ExerciseItem>> getExercises() async =>
      throw Exception('Asset load failed');

  @override
  Future<List<WorkoutTemplate>> getWorkoutTemplates() async => const [];

  @override
  Future<List<ExerciseItem>> searchExercises({
    String query = '',
    String? muscleGroup,
    String? trackingType,
    String? difficulty,
  }) async => const [];
}

class _FailingFoodRepo implements FoodLibraryRepository {
  @override
  Future<List<FoodItem>> getFoods() async =>
      throw Exception('Asset load failed');

  @override
  Future<List<FoodItem>> searchFoods({
    String query = '',
    String? category,
    String? origin,
  }) async => const [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Bundled JSON libraries & repositories', () {
    test('exercise_library.json has >=40 unique exercises across all tracking types', () async {
      final repo = AssetExerciseLibraryRepository();
      final exercises = await repo.getExercises();
      expect(exercises.length, greaterThanOrEqualTo(40));
      expect(
        exercises.map((e) => e.exerciseId).toSet().length,
        exercises.length,
      );
      expect(
        exercises.map((e) => e.trackingType).toSet(),
        containsAll(['strength', 'bodyweight', 'cardio', 'time_based']),
      );

      final chest = await repo.searchExercises(muscleGroup: 'chest');
      expect(chest, isNotEmpty);
      expect(chest.every((e) => e.muscleGroup == 'chest'), isTrue);

      final plankSearch = await repo.searchExercises(query: 'plank');
      expect(plankSearch.any((e) => e.exerciseId == 'ex_plank'), isTrue);
    });

    test('workout_templates.json has >=8 valid templates referencing bundled exercises', () async {
      final repo = AssetExerciseLibraryRepository();
      final exercises = await repo.getExercises();
      final validIds = exercises.map((e) => e.exerciseId).toSet();
      final templates = await repo.getWorkoutTemplates();

      expect(templates.length, greaterThanOrEqualTo(8));
      expect(
        templates.map((t) => t.templateId).toSet().length,
        templates.length,
      );
      for (final tpl in templates) {
        for (final ex in tpl.exercises) {
          expect(validIds.contains(ex.exerciseId), isTrue);
        }
      }
      expect(templates.any((t) => t.difficulty == 'beginner'), isTrue);
      expect(templates.any((t) => t.difficulty == 'intermediate'), isTrue);
      expect(templates.any((t) => t.location == 'home'), isTrue);
      expect(templates.any((t) => t.location == 'gym'), isTrue);
    });

    test('food_library.json has >=50 unique Sri Lankan & international foods and accurate gram math', () async {
      final repo = AssetFoodLibraryRepository();
      final foods = await repo.getFoods();
      expect(foods.length, greaterThanOrEqualTo(50));
      expect(foods.map((f) => f.foodId).toSet().length, foods.length);

      final sriLankan = await repo.searchFoods(origin: 'sri_lankan');
      final intl = await repo.searchFoods(origin: 'international');
      expect(sriLankan, isNotEmpty);
      expect(intl, isNotEmpty);

      final kottu = foods.firstWhere(
        (f) => f.foodId == 'food_sl_kottu_roti_chicken',
      );
      expect(kottu.fibrePer100g, isNull);
      final kottu200 = kottu.calculateForGrams(200);
      expect(kottu200.caloriesKcal, closeTo(430, 0.01));
      expect(kottu200.fibreG, isNull);

      final chicken = foods.firstWhere(
        (f) => f.foodId == 'food_intl_chicken_breast',
      );
      final chicken150 = chicken.calculateForGrams(150);
      expect(chicken150.proteinG, closeTo(46.5, 0.01));
      expect(chicken150.fibreG, 0.0);
    });

    test(
      'guest_demo_data.json loads locally and is labelled fictional demo data',
      () async {
        final repo = AssetGuestDemoRepository();
        final demo = await repo.getDemoData();
        expect(demo.isDemoData, isTrue);
        expect(demo.label.toLowerCase(), contains('sample'));
        expect(demo.summary.latestWeightKg, greaterThan(0));
      },
    );
  });

  group('Library UI, navigation & guest isolation', () {
    test('RouteGuard allows library routes for guest and eligible only', () {
      expect(
        RouteGuard.allows(AppRoutes.exerciseLibrary, AccessState.guest),
        isTrue,
      );
      expect(
        RouteGuard.allows(AppRoutes.exerciseLibrary, AccessState.eligible),
        isTrue,
      );
      expect(
        RouteGuard.allows(AppRoutes.exerciseLibrary, AccessState.visitor),
        isFalse,
      );
      expect(
        RouteGuard.allows(AppRoutes.foodLibrary, AccessState.guest),
        isTrue,
      );
      expect(
        RouteGuard.allows(AppRoutes.foodLibrary, AccessState.eligible),
        isTrue,
      );
      expect(
        RouteGuard.allows(
          AppRoutes.foodLibrary,
          AccessState.verificationRequired,
        ),
        isFalse,
      );
    });

    testWidgets(
      'ExerciseLibraryScreen supports search, filter, details, empty & error states',
      (t) async {
        await t.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark,
            home: const ExerciseLibraryScreen(),
          ),
        );
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await t.pumpAndSettle();
        expect(find.text('Barbell Bench Press'), findsOneWidget);

        await t.enterText(find.byType(TextField), 'Plank');
        await t.pumpAndSettle();
        expect(find.text('Forearm Plank'), findsOneWidget);

        await t.tap(find.text('Forearm Plank'));
        await t.pumpAndSettle();
        expect(find.text('General Instructions'), findsOneWidget);
        await t.ensureVisible(find.text('Close'));
        await t.tap(find.text('Close'));
        await t.pumpAndSettle();

        await t.enterText(find.byType(TextField), 'zzzz_nonexistent');
        await t.pumpAndSettle();
        expect(find.text('No matching exercises'), findsOneWidget);
        await t.tap(find.text('Clear Filters'));
        await t.pumpAndSettle();
        expect(find.text('Barbell Bench Press'), findsOneWidget);

        await t.pumpWidget(
          MaterialApp(
            home: ExerciseLibraryScreen(
              key: const ValueKey('failing-exercise'),
              repository: _FailingExerciseRepo(),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Unable to load exercises'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
      },
    );

    testWidgets(
      'FoodLibraryScreen supports search, origin filter, gram calculation & error state',
      (t) async {
        await t.pumpWidget(
          MaterialApp(theme: AppTheme.light, home: const FoodLibraryScreen()),
        );
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await t.pumpAndSettle();

        await t.tap(find.text('Sri Lankan'));
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextField), 'Kottu');
        await t.pumpAndSettle();
        expect(find.text('Chicken Kottu Roti'), findsOneWidget);

        await t.tap(find.text('Chicken Kottu Roti'));
        await t.pumpAndSettle();
        expect(find.text('Fibre: Unavailable'), findsOneWidget);
        await t.enterText(
          find.widgetWithText(TextField, 'Quantity (g)'),
          '200',
        );
        await t.pumpAndSettle();
        expect(find.text('Calories: 430.0 kcal'), findsOneWidget);
        await t.ensureVisible(find.text('Close'));
        await t.tap(find.text('Close'));
        await t.pumpAndSettle();

        await t.pumpWidget(
          MaterialApp(
            home: FoodLibraryScreen(
              key: const ValueKey('failing-food'),
              repository: _FailingFoodRepo(),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Unable to load foods'), findsOneWidget);
      },
    );

    testWidgets(
      'Guest can open Exercise Library and Food Library from Workout and Nutrition tabs',
      (t) async {
        await t.pumpWidget(const FitPulseApp());
        await t.tap(find.text('Continue as Guest'));
        await t.pumpAndSettle();

        await t.tap(find.text('Workout'));
        await t.pumpAndSettle();
        await t.tap(find.text('Open Exercise Library'));
        await t.pump();
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await t.pumpAndSettle();
        expect(find.text('Exercise Library'), findsOneWidget);
        await t.pageBack();
        await t.pumpAndSettle();

        await t.tap(find.text('Nutrition'));
        await t.pumpAndSettle();
        await t.tap(find.text('Open Food Library'));
        await t.pump();
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await t.pumpAndSettle();
        expect(find.text('Food Library'), findsOneWidget);
      },
    );
  });
}

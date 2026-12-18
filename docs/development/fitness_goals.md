# FitPulse M07.7 – Fitness Goals & Daily Goal Progress

## Overview

The Fitness Goals module centralizes goal creation, lifecycle management (active, paused, completed), goal history snapshots, cross-module goal integration, and FitPulse's signature **Daily Goal Progress** calculation across Workout, Nutrition, Hydration, and Sleep.

## Architecture & Data Model

- **Models** (`lib/features/goals/models/fitness_goal.dart`):
  - `FitnessGoal` aligned with `users/{uid}/fitness_goals/{goalId}` (`goalId`, `goalName`, `category`, `metricType`, `comparisonType`, `targetValue`, `minimumTarget`, `maximumTarget`, `startingValue`, `unit`, `frequency`, `startDate`, `endDate`, `status`, `reminderEnabled`, `createdAt`, `updatedAt`).
  - `GoalHistoryEntry` aligned with `users/{uid}/goal_history/{historyId}` where `historyId = '${goalId}_$recordDate'`, preserving immutable `targetSnapshot` maps and updating only `actualValue`, `achievementStatus`, `progressPercentage`, and server `calculatedAt`.
  - Enforces all 10 approved metric/unit pairs across `workout`, `nutrition`, `hydration`, `sleep`, and `weight`, all 4 comparison types (`minimum`, `maximum`, `target`, `range`), and all 3 frequencies (`daily`, `weekly`, `long_term`).
- **Calculation Engine** (`lib/features/goals/models/goal_calculation_engine.dart`):
  - **Workout**: Counts only `status == 'completed'` `WorkoutSession`s (`cancelled`, `skipped`, `in_progress`, and `partially_completed` sessions are excluded).
  - **Nutrition**: Aggregates consumed `MealRecord`s (`MealPlan`s excluded); `fibre_g` returns missing data when no meal in the window records fibre.
  - **Hydration**: Sums `WaterRecord.quantityMl` over the active window.
  - **Sleep**: Uses `SleepCalculator.calculateNonOverlappingMinutes` with wake-up local date attribution (`sleepDate`), preventing double-counting of overlapping intervals.
  - **Weight**: Uses latest `WeightRecord` on or before the evaluation date, supporting `startingValue`, weight loss/gain direction, and zero-distance targets.
  - **Missing Data**: Missing records never count as achieved (including for `maximum` goals).
  - **Daily Goal Progress**:
    - Formula: `Achieved applicable categories / Total applicable categories * 100` across `workout`, `nutrition`, `hydration`, `sleep`.
    - Excludes unconfigured categories, `paused` goals, goals outside `[startDate, endDate]`, `weight` goals, and workout rest days (`UserProfile.preferredWorkoutDays`).
    - Nutrition counts as achieved only when all active daily nutrition goals are achieved; multiple goals in one category still count as 1 category.
    - Returns `null` (`N/A`) when no categories are applicable.
- **Repository & ViewModel**:
  - `lib/features/goals/repositories/goals_repository.dart` (`GoalsRepository`, `FirestoreGoalsRepository` with lazy `FirebaseFirestore.instance`, `includeMetadataChanges: true`, 2s offline write fallback, and `onAsyncWriteError`).
  - `lib/features/goals/viewmodels/goals_viewmodel.dart` (`GoalsViewModel` consuming live module records from `WorkoutViewModel`, `NutritionViewModel`, `WaterViewModel`, `SleepViewModel`, and `WeightViewModel` without duplicate Firestore streams).
- **UI & Cross-Module Integration**:
  - `lib/features/goals/widgets/daily_goal_progress_widget.dart` (`DailyGoalProgressWidget` — reusable for M07.8 Main Dashboard).
  - `lib/features/goals/views/fitness_goals_screen.dart` (`FitnessGoalsScreen`, `GoalEditorDialog`).
  - `lib/features/goals/views/goal_history_screen.dart` (`GoalHistoryScreen`).
  - Wired into `MoreScreen`, `AppRoutes.goals` / `AppRoutes.goalHistory`, `HealthDashboardTab` (Target Weight), and `NutritionDashboardTab` (Calorie Goal), while sharing `goal_daily_water` and `goal_daily_sleep` documents with Water & Sleep dashboards.

## Guest Mode, Offline & Security

- Guest Mode previews fictional goals from `assets/data/guest_demo_data.json` in read-only mode; restricted actions open `GuestAccessDialog`.
- `goal_history` updates never modify `historyId`, `goalId`, `recordDate`, or `targetSnapshot`, and `goal_history` deletion is never attempted (prohibited by `firestore.rules`).
- Client-calculated `goal_history` entries are client-computed snapshots, not trusted server-generated records.
- Hosted `firestore.rules` (SHA-256 `DAC87B41112B54C787B0D1822A281DFCCE17101A209DB0F3E1F9B21F6FA2C6F0`) remain unchanged.

## Verification Summary

- `flutter analyze --no-pub`: **0** issues.
- `flutter test --no-pub --reporter expanded`: **189/189** passed (including `test/features/goals/fitness_goals_module_test.dart`).
- `firestore_rules.test.mjs` (`demo-fitpulse`): **29/29** security blocks passed.
- `auth_emulator_integration.test.mjs` (`demo-fitpulse`): **2/2** passed.
- `tool/android_goals_e2e.ps1` on `emulator-5554` (`demo-fitpulse`): Android E2E verification with Firestore document checks and **23** screenshots under `%USERPROFILE%\Documents\FitPulse-evidence\M07.7\`.

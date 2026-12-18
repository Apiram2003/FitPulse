# FitPulse M07.8 – Main Dashboard & Core Module Integration

## Overview

The Main Dashboard (`HomeDashboardTab`) integrates all core FitPulse modules—Workout, Nutrition, Water Intake, Sleep Tracking, Weight & BMI, and Fitness Goals (with `DailyGoalProgressWidget`)—into a unified, date-navigable Home tab using FitPulse's MVVM + Repository + Provider architecture without introducing duplicate Firestore listeners or redundant dashboard collections.

## Architecture & Data Flow

- **Derived-State Calculation Engine** (`lib/features/dashboard/models/dashboard_summary.dart` — `DashboardSummaryEngine`):
  - Computes all dashboard cards dynamically from live ViewModel state (`WorkoutViewModel`, `NutritionViewModel`, `WaterViewModel`, `SleepViewModel`, `WeightViewModel`, `GoalsViewModel`, and `AuthSessionController`).
  - **Header & Date Navigation**: Displays time-appropriate greeting (`Good morning` / `Good afternoon` / `Good evening`), authenticated `fullName` (or `Guest`), local date, Previous/Next day navigation, `Today` shortcut, and aggregated `SyncStatusIndicator` (`Pending changes`, `Offline`, `Sync error`, or `Synchronised`).
  - **Daily Goal Progress**: Reuses `DailyGoalProgressWidget` and `GoalCalculationEngine` from M07.7, updating dynamically when `selectedDate` changes or source records are added/edited/deleted.
  - **Module Summaries**:
    - **Workout**: Scheduled plans, `completed` sessions (`cancelled`/`skipped`/`in_progress`/`partially_completed` excluded), total duration, and upcoming plan.
    - **Nutrition**: Consumed `MealRecord` calories, protein, carbs, fat, optional fibre (preserved as `null` when unavailable), configured calorie target, and remaining calories (`MealPlan`s excluded).
    - **Water Intake**: Selected-date total ml, configured target, percentage, and inline `+250 ml` / `+500 ml` quick-add buttons.
    - **Sleep**: Non-overlapping sleep duration via `SleepCalculator`, wake-up local date attribution, quality label, target, and remaining duration.
    - **Weight & BMI**: Latest record on or before `selectedDate` (future records excluded on historical dates), BMI & category via `BmiCalculator`, configured target weight, and adult BMI screening disclaimer.
  - **Weekly Overview (7D) & Recent Activity**:
    - 7-day overview distinguishes missing days (`null`) from recorded days and reports average over recorded days.
    - Recent activity merges completed workouts, meals, water logs, sleep sessions, and weight check-ins up to `selectedDate`, sorted descending by timestamp.
- **Quick Add** (`lib/features/dashboard/widgets/quick_add_bottom_sheet.dart` — `QuickAddBottomSheet`):
  - Reuses existing validated module forms and flows (`WorkoutDashboardTab`, `MealRecordEditorScreen`, `WaterDashboardScreen`, `SleepRecordEditorDialog`, `WeightRecordEditorDialog`) and enforces `GuestAccessDialog` in Guest Mode.
- **Error, Loading & Offline States**:
  - Initial loading displays `LoadingStateWidget` only while all modules are loading with empty data.
  - Recoverable errors display an inline retry banner without hiding other loaded module cards.
  - Offline persistence reuses Firestore cache metadata (`hasPendingWrites`, `isFromCache`).

## Verification Summary

- `flutter analyze --no-pub`: **0** issues.
- `flutter test --no-pub --reporter expanded`: **192/192** passed (including `test/features/dashboard/main_dashboard_module_test.dart`).
- `firestore_rules.test.mjs` (`demo-fitpulse`): **29/29** security blocks passed.
- `auth_emulator_integration.test.mjs` (`demo-fitpulse`): **2/2** passed.
- `tool/android_dashboard_e2e.ps1` on `emulator-5554` (`demo-fitpulse`): Verified live 75% -> 100% -> 75% Daily Goal Progress transitions, offline cached dashboard, pending writes, reconnection, Dark mode, 320px compact layout, and 2.0x enlarged text, with **23** screenshots under `%USERPROFILE%\Documents\FitPulse-evidence\M07.8\`.

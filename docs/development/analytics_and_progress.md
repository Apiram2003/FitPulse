# FitPulse M08.1 – Analytics & Progress Reports

## Overview

The Analytics module provides multi-period progress analytics (`7D`, `30D`, `90D`, and validated `Custom` date ranges) across Workout, Nutrition, Weight & BMI, Water Intake, Sleep, and Fitness Goals, plus a reusable `ProgressReportData` structure prepared for future M08.3 PDF export.

## Architecture & Data Flow

- **Engine & Report Data** (`lib/features/analytics/models/analytics_models.dart`):
  - `AnalyticsDateRange`: Validates custom ranges (`end >= start`, `end <= today`, `<= 366` days) and computes `previousComparableRange()` for period comparisons.
  - `AnalyticsEngine`: Pure, stateless calculation engine reading live ViewModel state (`WorkoutViewModel`, `NutritionViewModel`, `WeightViewModel`, `WaterViewModel`, `SleepViewModel`, `GoalsViewModel`) without duplicate Firestore listeners or redundant analytics collections.
  - `ProgressReportData`: Reusable report-data structure containing selected range, generation timestamp, account label, data-completeness flag, all 6 module summaries, period comparisons, and health disclaimers.
- **Aggregation Formulas & Conventions**:
  - **Workout**: Counts only `status == 'completed'` sessions (`cancelled`, `skipped`, `in_progress`, and `partially_completed` excluded; `partiallyCompletedCount` tracked separately). Strength volume = `sum(reps * weightKg)` across completed strength/reps_weight sets.
  - **Nutrition**: Aggregates consumed `MealRecord`s (`MealPlan`s excluded). Recorded-day averages divide by `loggedDayCount` (unrecorded days are never treated as zero). Missing `totalFibre` is preserved as `null`. Macro energy estimate uses `4 * protein + 4 * carbs + 9 * fat` and is displayed separately from recorded total calories.
  - **Weight & BMI**: Uses only `WeightRecord`s within `[startDate, endDate]`, computing BMI via `BmiCalculator` without interpolating missing dates, and displaying the adult BMI screening disclaimer.
  - **Water & Sleep**: Uses `loggedDayCount` / `recordedDayCount` denominators, `SleepCalculator.calculateNonOverlappingMinutes` with wake-up `sleepDate` attribution, and `goal_history` snapshots for historical achieved-day counts (never applying current targets retrospectively).
  - **Fitness Goals**: Uses `GoalHistoryEntry` snapshots (`goal_history`) with category filtering, preserving historical `targetSnapshot`s and `N/A` when no applicable snapshots exist.
- **Charts & UI**:
  - `lib/features/analytics/widgets/analytics_bar_chart.dart` (`AnalyticsBarChart` `CustomPainter` with labelled Y-axis units, missing-data gaps, optional target line, and accessible `Semantics`).
  - `lib/features/analytics/views/analytics_screen.dart` (`AnalyticsScreen` wired to `AppRoutes.analytics` from `MoreScreen`).

## Guest Mode, Offline & Security

- Guest Mode previews fictional analytics from bundled demo data (`GoalsViewModel.guestDemo`) without Firestore access or anonymous auth.
- Offline Analytics operates on cached module records and displays `SyncStatusIndicator` plus a cached-data completeness notice.
- Hosted `firestore.rules` (SHA-256 `DAC87B41112B54C787B0D1822A281DFCCE17101A209DB0F3E1F9B21F6FA2C6F0`) remain unchanged.

## Verification Summary

- `flutter analyze --no-pub`: **0** issues.
- `flutter test --no-pub --reporter expanded`: **195/195** passed (including `test/features/analytics/analytics_module_test.dart`).
- `firestore_rules.test.mjs` (`demo-fitpulse`): **29/29** security blocks passed.
- `auth_emulator_integration.test.mjs` (`demo-fitpulse`): **2/2** passed.
- `tool/android_analytics_e2e.ps1` on `emulator-5554` (`demo-fitpulse`): Android E2E verification across 7D/30D/90D/Custom, all 6 module summaries, offline cached analytics, Dark theme, compact 320px, and 2.0x enlarged text, with **20** screenshots under `%USERPROFILE%\Documents\FitPulse-evidence\M08.1\`.

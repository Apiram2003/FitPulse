# FitPulse M07.5 – Water Intake Tracking Module

## Overview

The Water Intake Tracking module provides authenticated hydration logging, custom bottle configuration, daily hydration goal tracking, historical record browsing, and 7-day/30-day progress visualization using FitPulse's MVVM + Repository + Provider architecture and Material 3 design system.

## Architecture & Key Components

- **Models & Calculators**:
  - `lib/features/health/models/hydration_calculator.dart` (`HydrationCalculator`):
    - Preset quick-add amounts: `150`, `250`, `500`, `750` ml.
    - Technical water amount bounds: `1..10000` ml (`minWaterMl..maxWaterMl`).
    - Daily target bounds: `250..10000` ml (`minDailyGoalMl..maxDailyGoalMl`).
    - Custom bottle bounds: `100..5000` ml (`minBottleCapacityMl..maxBottleCapacityMl`, default `500` ml).
    - Computes daily total, remaining quantity, goal percentage (clamped `0..100` for progress bars while preserving raw total), and local `YYYY-MM-DD` date keys.
  - `lib/features/health/models/water_record.dart` (`WaterRecord`):
    - Mirrors `users/{uid}/water_records/{recordId}`: `recordId`, `quantityMl`, `recordedAt`, `recordDate` (`YYYY-MM-DD`), optional `notes`, `createdAt`, `updatedAt`, plus local sync metadata (`hasPendingWrites`, `isFromCache`).
- **Repository**:
  - `lib/features/health/repositories/water_repository.dart` (`WaterRepository`, `FirestoreWaterRepository`):
    - Lazy `FirebaseFirestore` resolution via `FirebaseFirestore.instance` (avoiding eager initialization before `Firebase.initializeApp()`).
    - Streams `users/{uid}/water_records` ordered by `recordedAt` descending with `includeMetadataChanges: true`.
    - Reads/writes daily water target under `users/{uid}/fitness_goals/goal_daily_water` (`goalId: 'goal_daily_water'`, `category: 'hydration'`, `metricType: 'water_ml'`, `unit: 'ml'`, `comparisonType: 'minimum'`, `targetValue`, `frequency: 'daily'`, `status: 'active'`, `startDate`, `createdAt`, `updatedAt`).
    - Uses a 2-second offline write fallback (`_awaitWrite`) so locally queued Firestore writes return immediately while offline and surface asynchronous server rejections via `onAsyncWriteError`.
- **ViewModel**:
  - `lib/features/health/viewmodels/water_viewmodel.dart` (`WaterViewModel`):
    - Session-bound via `bindSession` with `SubscriptionBag` cleanup and stale-UID guards on logout/account switch.
    - Persists per-UID custom bottle capacity locally via `SharedPreferences` (`water_bottle_ml_<uid>`).
    - Prevents duplicate concurrent submissions while allowing repeated intentional quick-add logs.
    - Computes daily totals, remaining ml, completion percentage, daily/weekly summaries, and 7D/30D chart series.
- **UI & Navigation**:
  - `lib/features/health/views/water_dashboard_screen.dart` (`WaterDashboardScreen`) — Daily summary, date navigation, quick-add buttons (`150`, `250`, `500`, `750` ml), custom amount sheet, custom bottle configuration & quick log, daily goal configuration, recent records, and 7D/30D `WaterIntakeChart`.
  - `lib/features/health/views/water_history_screen.dart` (`WaterHistoryScreen`) — Full history, date filtering, record detail sheet, editing, and confirmation-guarded deletion (`ConfirmationDialog`).
  - `lib/features/health/widgets/water_intake_chart.dart` (`WaterIntakeChart`) — Custom-painted 7D/30D bar chart with goal threshold line.
  - Integrated into `HealthDashboardTab` (`lib/features/health/views/health_dashboard_tab.dart`) and centralized routes (`AppRoutes.waterDashboard`, `AppRoutes.waterHistory`).

## Guest Mode & Security

- Guest Mode displays local sample data from `assets/data/guest_demo_data.json` in read-only mode.
- Attempting to log water, configure a bottle, set a daily goal, or edit/delete records in Guest Mode opens `GuestAccessDialog` without performing Firestore writes or Firebase Anonymous Authentication.
- Hosted `firestore.rules` (SHA-256 `DAC87B41112B54C787B0D1822A281DFCCE17101A209DB0F3E1F9B21F6FA2C6F0`) remain unchanged and enforce UID ownership, email verification, completed profile, and strict field validation on `water_records` and `fitness_goals`.

## Documented Limitation

- **Custom bottle capacity storage**: The approved `firestore.rules` schema for `users/{uid}` does not include a `customBottleCapacityMl` field, and `fitness_goals` / `water_records` contracts do not store bottle capacity. Therefore, custom bottle capacity is stored per UID in `SharedPreferences` (`water_bottle_ml_<uid>`) rather than Cloud Firestore, so it is local to the device/installation and not synced across devices. Hosted rules were intentionally left unmodified per M07.5 scope.

## Verification Summary

- `flutter analyze --no-pub`: **0** issues.
- `flutter test --no-pub --reporter expanded`: **174/174** passed (including `test/features/health/water_intake_module_test.dart`).
- `firestore_rules.test.mjs` (`demo-fitpulse`): **29/29** security blocks passed (**186** assertions).
- `auth_emulator_integration.test.mjs` (`demo-fitpulse`): **2/2** passed.
- `tool/android_water_e2e.ps1` on `emulator-5554` (`demo-fitpulse`): **7/7** E2E blocks passed with Firestore Emulator document verification and **22** screenshots saved under `%USERPROFILE%\Documents\FitPulse-evidence\M07.5\`.

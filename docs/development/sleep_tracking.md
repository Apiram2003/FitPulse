# FitPulse M07.6 – Sleep Tracking Module

## Overview

The Sleep Tracking module provides authenticated sleep interval logging, nearest-minute duration calculation, user-reported sleep quality tracking (`1..5`), daily sleep target integration, history filtering, and 7-day/30-day trend visualization using FitPulse's MVVM + Repository + Provider architecture and Material 3 design system.

## Architecture & Key Components

- **Models & Calculation Engine**:
  - `lib/features/health/models/sleep_calculator.dart` (`SleepCalculator`):
    - **Duration Formula**: `inBedMs = wakeUpTime.toUtc().millisecondsSinceEpoch - bedtime.toUtc().millisecondsSinceEpoch`; `roundedTimeInBedMinutes = (inBedMs + 30000) ~/ 60000`; `sleepDurationMinutes = roundedTimeInBedMinutes - awakeDurationMinutes` (matching `firestore.rules`).
    - **Overnight & Date Attribution Convention**: Every sleep session's `sleepDate` is attributed to the **wake-up local calendar date** (`FitPulseDateTime.formatLocalDate(wakeUpTime.toLocal())`), preventing duplicate attribution across midnight.
    - **Overlapping Sessions**: `calculateNonOverlappingMinutes` merges overlapping `[bedtime, wakeUpTime]` intervals so multiple sessions on the same date never double-count overlapping time.
    - **Bounds & Validation**: Rejects `wakeUpTime <= bedtime`, future `wakeUpTime`, negative `awakeDurationMinutes`, `awakeDurationMinutes * 60000 > inBedMs`, `sleepDurationMinutes < 1`, and `sleepDurationMinutes > 1440` (24 hours).
    - **Quality Scale**: Optional integer `1..5` (`1` Very poor, `2` Poor, `3` Fair, `4` Good, `5` Excellent) representing user-reported sleep quality rather than medical sleep-stage measurements.
    - **Analytics**: Average duration denominator is the count of distinct dates with at least one recorded sleep session (`recordedDayCount`), distinguishing unrecorded days (`null`) from recorded days.
  - `lib/features/health/models/sleep_record.dart` (`SleepRecord`):
    - Aligned with `users/{uid}/sleep_records/{recordId}`: `recordId`, `bedtime`, `wakeUpTime`, `sleepDate`, `awakeDurationMinutes`, `sleepDurationMinutes`, `sleepQuality`, `notes`, `createdAt`, `updatedAt`, plus local sync metadata (`hasPendingWrites`, `isFromCache`).
- **Repository**:
  - `lib/features/health/repositories/sleep_repository.dart` (`SleepRepository`, `FirestoreSleepRepository`):
    - Lazy `FirebaseFirestore` resolution via `FirebaseFirestore.instance`.
    - Streams `users/{uid}/sleep_records` ordered by `wakeUpTime` descending with `includeMetadataChanges: true`.
    - Reads/writes daily sleep target under `users/{uid}/fitness_goals/goal_daily_sleep` (`goalId: 'goal_daily_sleep'`, `category: 'sleep'`, `metricType: 'sleep_minutes'`, `unit: 'min'`, `comparisonType: 'minimum'`, `targetValue`, `frequency: 'daily'`, `status: 'active'`).
    - 2-second offline write fallback (`_awaitWrite`) with `onAsyncWriteError` forwarding.
- **ViewModel**:
  - `lib/features/health/viewmodels/sleep_viewmodel.dart` (`SleepViewModel`):
    - Session-bound via `bindSession` with `SubscriptionBag` cleanup and stale-UID guards on logout/account switch.
    - Duplicate-submission protection (`isSaving`), date navigation, and period filtering (`Today`, `7D`, `30D`, `All`).
- **UI & Navigation**:
  - `lib/features/health/views/sleep_dashboard_screen.dart` (`SleepDashboardScreen`, `SleepRecordEditorDialog`)
  - `lib/features/health/views/sleep_history_screen.dart` (`SleepHistoryScreen`)
  - `lib/features/health/widgets/sleep_duration_chart.dart` (`SleepDurationChart` `CustomPainter`)
  - Integrated into `HealthDashboardTab` (`lib/features/health/views/health_dashboard_tab.dart`) and centralized routes (`AppRoutes.sleepDashboard`, `AppRoutes.sleepHistory`).

## Guest Mode & Security

- Guest Mode displays local sample data from `assets/data/guest_demo_data.json` plus a local temporary Sleep Calculator dialog.
- Attempting to save records, set goals, or open Sleep History in Guest Mode opens `GuestAccessDialog` without Firestore writes or Firebase Anonymous Authentication.
- Hosted `firestore.rules` (SHA-256 `DAC87B41112B54C787B0D1822A281DFCCE17101A209DB0F3E1F9B21F6FA2C6F0`) remain unchanged.

## Verification Summary

- `flutter analyze --no-pub`: **0** issues.
- `flutter test --no-pub --reporter expanded`: **181/181** passed (including `test/features/health/sleep_tracking_module_test.dart`).
- `firestore_rules.test.mjs` (`demo-fitpulse`): **29/29** security blocks passed.
- `auth_emulator_integration.test.mjs` (`demo-fitpulse`): **2/2** passed.
- `tool/android_sleep_e2e.ps1` on `emulator-5554` (`demo-fitpulse`): **6/6** E2E blocks passed with Firestore Emulator document verification and **23** screenshots saved under `%USERPROFILE%\Documents\FitPulse-evidence\M07.6\`.

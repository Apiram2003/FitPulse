# FitPulse – Weight Tracking and BMI Module (M07.4)

## Overview

Milestone **M07.4** implements Weight Tracking, Profile Height Management, Adult BMI Calculation, Weight Progress Charting, and Weight & BMI History using FitPulse's MVVM architecture, Repository Pattern, Provider state management, and Material 3 design system.

## Architecture & Data Flow

### Models & Calculation Engine (`lib/features/health/models/`)
- **`BmiCalculator` & `WeightProgressCalculator`** (`bmi_calculator.dart`):
  - Computes `BMI = weightKg / ((heightCm / 100)^2)` with full internal precision and rounds only for display (`toStringAsFixed(2)`).
  - Classifies unrounded BMI into standard adult categories: `Underweight` (< 18.5), `Normal weight` (18.5 to < 25.0), `Overweight` (25.0 to < 30.0), and `Obesity` (>= 30.0).
  - Aggregates chronological weight records for 7-day, 30-day, 90-day, and all-time windows without fabricating or interpolating missing dates.
- **`WeightRecord`** (`weight_record.dart`):
  - Maps to `users/{uid}/weight_records/{recordId}` (`recordId`, `weightKg`, `heightCmSnapshot`, `recordedAt`, `recordDate`, `notes`, `createdAt`, `updatedAt`).
  - Preserves `heightCmSnapshot` so historical BMI remains accurate if the user updates their profile height later.

### Repository & ViewModel
- **`WeightRepository` & `FirestoreWeightRepository`** (`lib/features/health/repositories/weight_repository.dart`):
  - Lazily resolves `FirebaseFirestore.instance` (`_firestoreOverride != null || Firebase.apps.isNotEmpty`).
  - Exposes `hasPendingWrites` and `isFromCache` via `includeMetadataChanges: true`.
  - Uses a 2-second offline write fallback (`_awaitWrite`) with async error forwarding (`onAsyncWriteError`) so offline local writes unblock UI immediately and delayed rejections never go unhandled.
- **`WeightViewModel`** (`lib/features/health/viewmodels/weight_viewmodel.dart`):
  - Binds to `AuthSessionController` (`bindSession`), clearing state and `SubscriptionBag` on logout/account switch and ignoring stale UID callbacks.
- **Profile Height Integration**:
  - `ProfileRepository.updateHeightCm` and `AuthSessionController.updateProfileHeight` update `heightCm` on `users/{uid}` without duplicating height fields or altering historical `heightCmSnapshot` values.

### User Interface (`lib/features/health/`)
- **`HealthDashboardTab`**: Displays latest weight, current height with `Set Height` / `Update Height` dialog, current BMI & classification, previous weight & weight change, honest target-not-configured notice, `WeightTrendChart`, recent records, Guest fictional preview + `GuestAccessDialog` restrictions, and `SyncStatusIndicator`.
- **`WeightTrendChart`** (`widgets/weight_trend_chart.dart`): `CustomPainter` chart plotting actual recorded points only (0, 1, multiple, same-day, identical weights) with `Semantics` summary.
- **`BmiCalculatorScreen`**: Temporary adult BMI calculator available to Guest and Authenticated users without persisting inputs.
- **`WeightHistoryScreen`**: Latest-first history, 7D/30D/90D/All/date filtering, detail sheet with historical BMI, edit dialog, and delete confirmation.

## BMI & Scope Limitations
- BMI is a general adult screening measure, not a medical diagnosis or a complete assessment of individual health.
- Target weight integration awaits M07.7 Fitness Goals.
- Full cross-account persistent Firestore cache isolation remains scheduled for M09.

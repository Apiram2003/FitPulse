# FitPulse Core Data Foundation & Bundled Libraries (M07.1)

## 1. Reusable Data Foundation

- **`lib/core/utils/date_time_utils.dart` (`FitPulseDateTime`):** Local `YYYY-MM-DD` formatting, strict calendar parsing (rejecting impossible dates such as `2026-02-30`), `HH:mm` validation, and nearest-minute duration rounding (`(diffMs + 30000) ~/ 60000`).
- **`lib/core/utils/value_validators.dart` (`ValueValidators`):** Non-empty bounded text, optional trimmed text, positive/non-negative finite numeric checks (rejecting `NaN` and `±Infinity`), and integer bounds.
- **`lib/core/data/firestore_helpers.dart`:**
  - `DocumentSyncMetadata` (`hasPendingWrites`, `isFromCache`, `isConfirmedServer`) for future offline synchronisation status.
  - `RepositoryFailure` and `RepositoryErrorMapper` for safe user-facing errors without leaking paths or tokens.
  - `FirestoreUserScope` (`requireUid`, `userDoc`, `userSubcollection`, `generateStableId`, `auditCreateTimestamps`, `auditUpdateTimestamp`).
  - `SubscriptionBag` for deterministic stream subscription cancellation on sign-out or account switch.

## 2. Bundled JSON Libraries

1. **`assets/data/exercise_library.json` (44 exercises):**
   - Covers `strength`, `bodyweight`, `cardio`, and `time_based` tracking types across `beginner`, `intermediate`, and `advanced` levels (`chest`, `back`, `legs`, `shoulders`, `arms`, `core`, `cardio`, `full_body`).
   - Includes `exerciseId`, `name`, `muscleGroup`, `trackingType`, `equipment`, `difficulty`, `description`, and `instructions`.
2. **`assets/data/food_library.json` (54 foods):**
   - Includes Sri Lankan (`sri_lankan`: 24 items, e.g., Samba/Red rice, String Hoppers, Kurakkan String Hoppers, Hoppers, Kiribath, Pittu, Pol Roti, Parippu, Ambul Thiyal, Pol Sambol, Gotukola, Polos, Chicken Kottu Roti, Vegetarian Rice & Curry, King Coconut) and International (`international`: 30 items).
   - **Sources & Limitations:** Standard whole/single-ingredient foods reference USDA FoodData Central (`isEstimated: false`). Composite Sri Lankan dishes and regional items are clearly marked `isEstimated: true` with `Sri Lankan Culinary Composite Estimate` / `MRI Sri Lanka Food Composition` notes; unavailable fibre values are stored as `null` (rendered as `Unavailable`, never `0 g`).
   - **Nutrition Calculation:** `FoodItem.calculateForGrams(grams)` scales per-100 g values linearly (`grams / 100.0`) and preserves `null` fibre when unavailable.
3. **`assets/data/workout_templates.json` (10 templates):**
   - Covers `beginner`, `intermediate`, `home`, `gym`, `outdoors`, `strength`, `cardio`, and `full_body` options referencing validated `exerciseId`s from `exercise_library.json`.
4. **`assets/data/guest_demo_data.json`:**
   - Clearly labelled fictional sample data (`isDemoData: true`) for local read-only Guest Mode without Firebase Anonymous Auth or Firestore access.

## 3. Implemented Screens & Navigation

- **`ExerciseLibraryScreen` (`lib/features/workout/views/exercise_library_screen.dart`):** Search, muscle-group `FilterChip`s, exercise detail bottom sheet with general instructions, loading/empty/error states, Light & Dark themes, and offline access.
- **`FoodLibraryScreen` (`lib/features/nutrition/views/food_library_screen.dart`):** Search, origin (`Sri Lankan` / `International`) and category filters, detail sheet with serving presets, interactive gram quantity calculator, source/estimated badges, and `Unavailable` fibre display.
- **Navigation (`MainNavigationScreen`, `AppRoutes`, `RouteGuard`, `AppRouter`):** Connected via `/exercise-library` from Workout and `/food-library` from Nutrition for both Guest and eligible authenticated users; `Workout plans` and `Meal records` remain honestly marked in development until M07.2–M07.3.

## 4. Verification Summary

- `flutter analyze --no-pub`: **0 issues**
- `flutter test --no-pub --reporter expanded`: **139/139 passed**
- `firestore_rules.test.mjs`: **29/29 blocks** (**186** assertions) passed
- `auth_emulator_integration.test.mjs`: **2/2** passed
- Offline Android UI verification (`emulator-5554`, Wi-Fi & mobile data disabled): **5/5** checks passed (`android-automation-results.txt`).

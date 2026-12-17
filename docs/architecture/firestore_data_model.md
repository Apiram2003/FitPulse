# FitPulse Firestore Data Model · M05.3

## Database Configuration

- **Project:** FitPulse (`fitpulse-apiram`, number `818525826040`)
- **Database ID:** `(default)`
- **Edition & Mode:** Standard edition, Firestore Native (`FIRESTORE_NATIVE`)
- **Location:** `asia-south1` (Mumbai)
- **Plan & Backups:** Spark (billing disabled), `DELETE_PROTECTION_DISABLED`, `POINT_IN_TIME_RECOVERY_DISABLED`
- **Reference Libraries:** Bundled JSON assets (`exercise_library.json`, `food_library.json`, `workout_templates.json`, `guest_demo_data.json`) remain local; no hosted reference collections are created.

```mermaid
erDiagram
  USERS ||--o{ CUSTOM_EXERCISES : owns
  USERS ||--o{ WORKOUT_PLANS : owns
  USERS ||--o{ WORKOUT_SESSIONS : owns
  USERS ||--o{ CUSTOM_FOODS : owns
  USERS ||--o{ MEAL_RECORDS : owns
  USERS ||--o{ MEAL_PLANS : owns
  USERS ||--o{ FAVOURITE_FOODS : owns
  USERS ||--o{ WEIGHT_RECORDS : owns
  USERS ||--o{ WATER_RECORDS : owns
  USERS ||--o{ SLEEP_RECORDS : owns
  USERS ||--o{ FITNESS_GOALS : owns
  USERS ||--o{ GOAL_HISTORY : owns
  USERS ||--|| SETTINGS_PREFERENCES : owns
  WORKOUT_PLANS ||--o{ WORKOUT_SESSIONS : "optional planId"
  MEAL_PLANS ||--o| MEAL_RECORDS : "optional consumedMealId / sourceMealPlanId"
  FITNESS_GOALS ||--o{ GOAL_HISTORY : "goalId snapshot"
```

## Common Conventions

- **Collection & Field Naming:** `snake_case` collections, `camelCase` fields.
- **Units:** Metric only (`cm`, `kg`, `g`, `ml`, `kcal`, `min`, `seconds`, `sessions`).
- **Timestamps:** Firestore `Timestamp` for event times and server-managed audit fields (`createdAt`, `updatedAt`, `calculatedAt`, `termsAcceptedAt`).
- **Dates & Times:** Local calendar date strings in `YYYY-MM-DD`; local times in `HH:mm`.
- **Offline & Conflict Handling:** Firestore offline persistence enabled; stable document IDs prevent duplicate writes on retry; field-level updates with last-write-wins semantics.
- **Historical Snapshots:** Workout plans/sessions, meal records/plans, weight records (`heightCmSnapshot`), and goal history (`targetSnapshot`) preserve point-in-time values independently of later edits or deletions.

## Logical Collection Contracts (14 Collections)

### 1. `users/{uid}`
- **Document ID:** Firebase Auth `uid` (immutable).
- **Required:** `uid`, `fullName` (1..120), `email` (must match `request.auth.token.email`), `profileCompleted` (`bool`), `termsVersion` (`'1.0'`), `termsAcceptedAt` (server `Timestamp`, immutable), `createdAt` (server `Timestamp`, immutable), `updatedAt` (server `Timestamp`).
- **Optional / Nullable (required once `profileCompleted == true`):** `dateOfBirth` (`YYYY-MM-DD`), `heightCm` (`> 0`), `fitnessObjective` (`general_fitness`, `build_strength`, `improve_endurance`, `manage_weight`, `other`), `experienceLevel` (`beginner`, `intermediate`, `advanced`), `activityLevel` (`low`, `moderate`, `high`), `workoutLocation` (`home`, `gym`, `outdoors`, `no_preference`), `preferredWorkoutDays` (list `<= 7` of unique `['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun']`, may be empty).
- **Always Optional / Nullable:** `gender` (`woman`, `man`, `non_binary`, `prefer_not_to_say`, or `null`), `preferredWorkoutTime` (`HH:mm` or `null`), `profilePhotoPath` (must be absent or `null` until Storage is authorised).
- **CRUD:** Read/Create/Update by verified owner; `profileCompleted` cannot revert `true -> false`; Delete denied (recursive cleanup is outside M05.3).

### 2. `users/{uid}/custom_exercises/{exerciseId}`
- **Required:** `exerciseId` (== doc ID, immutable), `name` (1..120), `muscleGroup` (1..80), `trackingType` (`strength`, `bodyweight`, `cardio`, `time_based`), `difficulty` (`beginner`, `intermediate`, `advanced`), `createdAt` (immutable), `updatedAt`.
- **Optional / Nullable:** `equipment` (`<= 80`), `description` (`<= 1000`), `notes` (`<= 1000`).
- **CRUD:** Full CRUD by verified owner with completed profile.

### 3. `users/{uid}/workout_plans/{planId}`
- **Required:** `planId` (== doc ID, immutable), `workoutName` (1..120), `scheduledDate` (`YYYY-MM-DD`), `location` (`home`, `gym`, `outdoors`, `no_preference`), `difficulty` (`beginner`, `intermediate`, `advanced`), `estimatedDurationMinutes` (`int > 0`), `exercises` (list `<= 50` maps), `status` (`scheduled`, `completed`, `skipped`, `cancelled`), `createdAt` (immutable), `updatedAt`.
- **Optional / Nullable:** `notes` (`<= 1000`), `sourceTemplateId` (`<= 120`).
- **CRUD:** Full CRUD by verified owner with completed profile.

### 4. `users/{uid}/workout_sessions/{sessionId}`
- **Required:** `sessionId` (== doc ID, immutable), `workoutName` (1..120), `startedAt` (`Timestamp`), `durationSeconds` (`int >= 0`), `exerciseRecords` (list `<= 50` maps with optional `setRecords` list), `totalExercises` (`int >= 0`), `completedExercises` (`int >= 0`, `<= totalExercises`), `status` (`in_progress`, `completed`, `partially_completed`, `skipped`, `cancelled`), `createdAt` (immutable), `updatedAt`.
- **Optional / Nullable:** `planId` (`<= 120`), `completedAt` (`Timestamp >= startedAt`, or `null` when in progress), `notes` (`<= 1000`).
- **CRUD:** Full CRUD by verified owner with completed profile.

### 5. `users/{uid}/custom_foods/{foodId}`
- **Required:** `foodId` (== doc ID, immutable), `foodName` (1..120), `category` (1..80), `origin` (1..80), `caloriesPer100g`, `proteinPer100g`, `carbohydratesPer100g`, `fatPer100g` (all finite numbers `>= 0`), `servingSizes` (list `<= 20` maps), `nutritionSource` (1..120), `createdAt` (immutable), `updatedAt`.
- **Optional / Nullable:** `fibrePer100g` (finite number `>= 0` or `null`, distinguishing missing data from zero).
- **CRUD:** Full CRUD by verified owner with completed profile.

### 6. `users/{uid}/meal_records/{mealId}`
- **Required:** `mealId` (== doc ID, immutable), `mealCategory` (`breakfast`, `lunch`, `dinner`, `snacks`), `mealDate` (`YYYY-MM-DD`), `recordedAt` (`Timestamp`), `foodItems` (list `1..50` maps), `totalCalories`, `totalProtein`, `totalCarbohydrates`, `totalFat` (finite `>= 0`), `createdAt` (immutable), `updatedAt`.
- **Optional / Nullable:** `totalFibre` (finite `>= 0` or `null`), `sourceMealPlanId` (`<= 120`), `notes` (`<= 1000`).
- **CRUD:** Full CRUD by verified owner with completed profile.

### 7. `users/{uid}/meal_plans/{mealPlanId}`
- **Required:** `mealPlanId` (== doc ID, immutable), `mealCategory` (`breakfast`, `lunch`, `dinner`, `snacks`), `plannedDate` (`YYYY-MM-DD`), `plannedTime` (`HH:mm`), `foodItems` (list `1..50` maps), `estimatedCalories` (finite `>= 0`), `status` (`planned`, `consumed`, `skipped`, `cancelled`), `createdAt` (immutable), `updatedAt`.
- **Optional / Nullable:** `consumedMealId` (`<= 120`), `notes` (`<= 1000`).
- **CRUD:** Full CRUD by verified owner with completed profile.

### 8. `users/{uid}/favourite_foods/{favouriteId}`
- **Document ID:** `{foodSource}_{foodId}` (validated as full string `favouriteId == foodSource + '_' + foodId`, supporting underscores in `foodId`).
- **Required:** `foodId` (1..120), `foodSource` (`bundled`, `custom`), `createdAt` (server `Timestamp`).
- **CRUD:** Create, Read, Delete by verified owner with completed profile; Update denied.

### 9. `users/{uid}/weight_records/{recordId}`
- **Required:** `recordId` (== doc ID, immutable), `weightKg` (finite `> 0`), `heightCmSnapshot` (finite `> 0`), `recordedAt` (`Timestamp`), `recordDate` (`YYYY-MM-DD`), `createdAt` (immutable), `updatedAt`.
- **Optional / Nullable:** `notes` (`<= 1000`).
- **CRUD:** Create allowed for eligible owners OR atomically during profile completion (`getAfter(users/{uid}).data.profileCompleted == true`); Read/Update/Delete for eligible owners.

### 10. `users/{uid}/water_records/{recordId}`
- **Required:** `recordId` (== doc ID, immutable), `quantityMl` (`int > 0`), `recordedAt` (`Timestamp`), `recordDate` (`YYYY-MM-DD`), `createdAt` (immutable), `updatedAt`.
- **Optional / Nullable:** `notes` (`<= 1000`).
- **CRUD:** Full CRUD by verified owner with completed profile.

### 11. `users/{uid}/sleep_records/{recordId}`
- **Required:** `recordId` (== doc ID, immutable), `bedtime` (`Timestamp`), `wakeUpTime` (`Timestamp > bedtime`), `sleepDate` (`YYYY-MM-DD`), `awakeDurationMinutes` (`int >= 0`, `<= timeInBed`), `sleepDurationMinutes` (`int > 0`, exact nearest-minute rounding: `roundedTimeInBedMinutes = (wakeUpTime.toMillis() - bedtime.toMillis() + 30000) / 60000`, `sleepDurationMinutes == roundedTimeInBedMinutes - awakeDurationMinutes`).
- **Optional / Nullable:** `sleepQuality` (`int` `1..5` or `null`; future UI labels: 1 Very poor, 2 Poor, 3 Fair, 4 Good, 5 Excellent), `notes` (`<= 1000`).
- **CRUD:** Full CRUD by verified owner with completed profile.

### 12. `users/{uid}/fitness_goals/{goalId}`
- **Required:** `goalId` (== doc ID, immutable), `goalName` (1..120), `category` + `metricType` + `unit` (validated combinations: `workout`: `workout_count`/`sessions`, `workout_duration_minutes`/`min`; `nutrition`: `calories`/`kcal`, `protein_g`/`g`, `carbohydrates_g`/`g`, `fat_g`/`g`, `fibre_g`/`g`; `hydration`: `water_ml`/`ml`; `sleep`: `sleep_minutes`/`min`; `weight`: `weight_kg`/`kg`), `comparisonType` (`minimum`, `maximum`, `range`, `target`), `frequency` (`daily`, `weekly`, `long_term`), `startDate` (`YYYY-MM-DD`), `status` (`active`, `paused`, `completed`), `reminderEnabled` (`bool`), `createdAt` (immutable), `updatedAt`.
- **Conditional / Optional:** `targetValue` required (`> 0`) for `minimum`/`maximum`/`target`; `minimumTarget` and `maximumTarget` required (`> 0`, `minimumTarget <= maximumTarget`) for `range`; `startingValue` (`> 0` or `null`); `endDate` (`YYYY-MM-DD >= startDate` or `null`).
- **CRUD:** Full CRUD by verified owner with completed profile.

### 13. `users/{uid}/goal_history/{historyId}`
- **Document ID:** `{goalId}_{recordDate}` (`historyId == goalId + '_' + recordDate`).
- **Required:** `historyId`, `goalId` (1..120), `recordDate` (`YYYY-MM-DD`), `targetSnapshot` (map validated for `metricType`+`unit` compatibility, `comparisonType`, conditional `targetValue` / `minimumTarget <= maximumTarget`, optional `startingValue`, and `frequency`), `achievementStatus` (`achieved`, `not_achieved`, `in_progress`, `not_applicable`), `calculatedAt` (server `Timestamp`).
- **Optional / Nullable:** `actualValue` (finite `>= 0` or `null`), `progressPercentage` (finite `>= 0` or `null`).
- **CRUD:** Create & Update by eligible owner (`historyId`, `goalId`, `recordDate`, `targetSnapshot` immutable on update); Delete denied. Application-generated history is not independently server-verified.

### 14. `users/{uid}/settings/preferences`
- **Document ID:** Fixed `preferences`.
- **Required:** `themeMode` (`light`, `dark`), `languageCode` (`en`), `measurementSystem` (`metric`), `dateFormat` (`yyyy-MM-dd`, `dd/MM/yyyy`), `timeFormat` (`12h`, `24h`), `firstDayOfWeek` (`monday`, `sunday`), `defaultAnalyticsPeriod` (`7d`, `30d`, `90d`), `notificationPreferences` (map with `enabled`, `workoutReminders`, `mealReminders`, `waterReminders`, `sleepReminders`, `goalReminders`, `dailySummaryReminders` booleans), `quietHours` (map with `enabled` bool, `startTime` & `endTime` `HH:mm`), `notificationPrivacy` (`full`, `private`), `updatedAt` (server `Timestamp`).
- **CRUD:** Read/Create/Update by eligible owner; Delete denied.

## Index Planning (`firestore.indexes.json`)

- **Automatic single-field indexes:** `weight_records.recordedAt` (no composite index needed).
- **Planned composite indexes (local in `firestore.indexes.json`, not deployed in M05.3):**
  - `workout_plans`: `(status ASC, scheduledDate ASC)`
  - `workout_sessions`: `(status ASC, startedAt DESC)`
  - `meal_records`: `(mealCategory ASC, recordedAt DESC)`
  - `meal_plans`: `(status ASC, plannedDate ASC)`
  - `water_records`: `(recordDate ASC, recordedAt DESC)`
  - `sleep_records`: `(sleepDate DESC, wakeUpTime DESC)`
  - `fitness_goals`: `(category ASC, status ASC)`
  - `goal_history`: `(goalId ASC, recordDate DESC)`

## Remaining M05.4 & M06 Requirements

- **M05.4:** Offline persistence verification and repository contracts/models.
- **M06 Onboarding Acceptance Checklist:** Save `users/{uid}` (`profileCompleted: true`) and the initial `weight_records/{recordId}` document in one atomic Firestore `WriteBatch` (Firestore Rules support this via `getAfter()`, but do not independently block solo `profileCompleted: true` updates).
- **Application-Layer Validation (M05.4/M06/M07):** Enforce per-element validation for dynamic nested lists (`workout_plans.exercises`, `workout_sessions.exerciseRecords`, `setRecords`, `custom_foods.servingSizes`, `meal_records.foodItems`, `meal_plans.foodItems`), nutrition calculations, calendar date validity, >= 18 age check, sleep overlap prevention, and nearest-minute sleep rounding (`(inBedMs + 30000) ~/ 60000`).

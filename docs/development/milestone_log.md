# FitPulse milestone log

| Milestone | Status | Evidence and scope |
| --- | --- | --- |
| M01 Requirements and planning | Approved | User-provided planning status |
| M02 Environment and GitHub | Completed | Initial commit 9f2a844 and environment rechecked in M04.0 |
| M03 UI/UX design planning | Approved | Design decisions only |
| M04.0 Baseline verification | Completed and approved | Clean develop, Android emulator connected, analysis clean, one starter widget test passed |
| M04.1 Application foundation | Reviewed and approved | FitPulseApp extraction, starter counter, instructions, architecture plan and two widget tests |
| M04.2 Dependencies and assets | Reviewed and approved | Three direct packages, four static Inter fonts, licence and bundle verification |
| M04.3 Colours and typography | Reviewed and approved | Centralised tokens, Inter on the counter, contrast calculations and scaling checks |
| M04.4 Light and Dark themes | Reviewed and approved | Material themes, Appearance, Provider and local persistence |
| M04.5 Reusable UI components | Reviewed and approved | Nine shared components, debug preview and 22 additional tests |
| M04.6 Navigation and routes | Reviewed and approved | Welcome, local guest shell, More, central routing and access policy |
| M04.7 Authentication UI | Reviewed and approved | Five forms, validators and guarded route integration |
| M05.1 Firebase environment | Reviewed and approved | FitPulse active on Spark, browser access unverified |
| M05.2 Android FlutterFire | Reviewed and approved | [SDK setup and evidence](firebase_sdk_integration.md), 87 passing tests, debug APK |
| M05.3 Firestore structure & rules | Reviewed and approved | `(default)` DB in `asia-south1`, [data model](../architecture/firestore_data_model.md), [rules](firestore_security_rules.md), owner-verified SHA-256 `DAC87B41`, 29/29 blocks (186 assertions) |
| M05.4 Backend connection & security | Reviewed and approved | [Connection verification](backend_connection_verification.md), hosted `permission-denied`, 29/29 emulator blocks, 87/87 Flutter tests, debug APK |
| M06.1 Auth config, legal & architecture | Reviewed and approved | Offline Terms & Privacy (`v1.0`, R. Apiram), password policy `8..4096`, [auth architecture](../architecture/authentication_architecture.md), [config](authentication_configuration.md), 93/93 Flutter tests, 29/29 emulator blocks |
| M06.2 Registration & email verification | Reviewed and approved | [Registration & verification](registration_and_email_verification.md), `FirebaseAuthRepository`, `AuthSessionController`, 105/105 Flutter tests, 1/1 Auth Emulator test, 29/29 security blocks |
| M06.3 Login, recovery & session | Reviewed and approved | [Login & recovery](login_and_password_recovery.md), `LoginScreen`, `ForgotPasswordScreen`, logout & `authStateChanges`, 114/114 Flutter tests, 1/1 Auth Emulator test, 29/29 security blocks |
| M06.4 Profile setup & onboarding | Implemented, awaiting review | [Onboarding](profile_setup_and_onboarding.md), `UserProfile`, `FirestoreProfileRepository`, atomic `WriteBatch`, 121/121 Flutter tests, 2/2 emulator integration tests, 29/29 security blocks |

## AI assistance on 17 December 2026

OpenAI Codex inspected the project, GitHub branches and Android environment
and ran baseline checks for M04.0. No tracked files changed in that step.

For M04.1 Codex refactored startup on feature/m04-ui-foundation, adapted the
counter test, added the title test and wrote project guidance and documentation.
Dart formatted three files. Flutter analysis found no issues and both widget
tests passed. The debug APK built with a Java native-access warning. ADB
installed and cold-started it on emulator-5554. A screenshot showed FitPulse,
zero and the increment button. The widget test verified the increment.

Feature screens, final styling, Provider, repositories and Firebase remain
planned at the end of M04.1. These checks cover only the starter application.

For M04.2 Codex resolved the [approved packages](dependencies_and_assets.md),
extracted Inter 4.1 and its licence, configured the bundle, added an asset
test and updated documentation. After correcting the initial map comparison
in the test, analysis was clean and all three tests passed. The debug APK
built with Java native-access and SDK XML warnings. SHA-256 checks matched
all five bundled files to the official archive. On emulator-5554, a cold
launch showed FitPulse and tapping increment changed the counter. No
visual Inter rendering check was performed. Theme integration remains pending.

For M04.3 Codex implemented the [design system](design_system.md) tokens,
styled the temporary counter, calculated contrast and added ten tests.
Formatting and analysis passed. All 13 tests passed, including the original
three. The debug APK built with a Java native-access warning. On emulator-5554
both 1.0 and 2.0 font scales showed the title and counter changing from zero
to one without visible overflow. Four screenshots were saved outside Git in
Documents/FitPulse-evidence/M04.3. The original 1.0 setting was restored.
Bundle and widget tests checked Inter registration and selection separately
from visual inspection. Full theme management remains planned for M04.4.

For M04.4 Codex implemented [theme selection](theme_implementation.md),
added 14 tests and documented the results. The existing scaling test caught
a capped counter title, so the flexible header was retained. Analysis was
clean and all 27 tests passed. Codex built and installed the debug APK,
verified both modes across offline cold restarts, captured ten screenshots
outside Git and restored emulator connectivity and font scale.

For M04.5 Codex implemented and documented the [shared components](reusable_components.md)
and debug preview, added widget tests and ran analysis, all 49 tests and
the Android debug build successfully. Codex checked both themes, enlarged
text, interactions and cold restarts on emulator-5554. The 19 screenshots
remain outside Git. No authentication or synchronisation was implemented.

For M04.6 Codex replaced the counter with Welcome, centralised routing and
added a local guest shell, More and a deny-by-default policy. Codex adapted
five counter-dependent tests and added twenty cases. Analysis, 69 tests
and the debug build passed. Android checks included tab retention, restricted
access, back, guest exit, appearance restoration and enlarged text. See
[navigation architecture](../architecture/navigation_architecture.md) for
the flow, evidence and limits. No authenticated sessions were created.

For M04.7 Codex added [authentication UI](authentication_ui.md), updated
four obsolete notice checks and added 14 tests. Analysis, all 83 tests and
the debug build passed. Codex checked the public forms on Android and the
protected stages in isolated tests. The 18 screenshots remain outside Git.
Git work continues on feature/m04-ui-foundation from a53e729 with the
milestone commit `feat: implement authentication screens and form validation`.

For M05.1 Codex verified the baseline, installed the official global CLIs,
reviewed tagged plugin requirements, documented [the environment plan](firebase_environment_setup.md)
and extended credential ignore patterns. Analysis was clean and 83 tests passed.
After owner sign-in, Codex independently verified the CLI session and both
accessible IDs, `mecanicaldb` and `mechanicaldb-939db`. Neither was selected.
With explicit owner approval, Codex created only FitPulse (`fitpulse-apiram`,
number `818525826040`) using Firebase CLI. Both original IDs remained listed.
The CLI and Google APIs confirmed ACTIVE status. Billing was disabled with
no linked account (Spark), and Analytics was unlinked. Browser console access
remains unverified. Analysis and all 83 tests passed before and after creation.
No application changes or integrations were made during M05.1.
Redacted evidence is outside Git in
`%USERPROFILE%\Documents\FitPulse-evidence\M05.1\`.

For M05.2 Codex assisted with Android registration, FlutterFire configuration,
the three dependencies, startup and retry, four isolated tests, documentation,
configuration review and Android emulator checks. The work resumed from
uncommitted changes on `feature/m04-ui-foundation` at `9741719`.
The milestone commit is `feat: integrate FlutterFire SDK and Firebase initialisation`.
See `%USERPROFILE%\Documents\FitPulse-evidence\M05.2\git-verification.txt`
for the local and origin comparison. M05.3 requires separate approval.

## Transition to Google Antigravity (17 December 2026)

Development transitioned from OpenAI Codex to Google Antigravity on
`feature/m04-ui-foundation` at `583806fdf93ab5addde454aecf4c1a06b8e37c73` after
Codex usage limits were reached. Antigravity completed a read-only handover and
baseline recovery check (`flutter analyze --no-pub` clean, 87/87 tests passing
after freeing `C:` disk space).

For M05.3, the owner provisioned `(default)` Firestore Standard (Native) in
`asia-south1` via Firebase Console and confirmed Production mode rules and
M01.10 data contracts. Google Antigravity authored `firestore.rules`,
`firestore.indexes.json`, local-only `firebase.json` emulator configuration,
and an isolated 24-block `@firebase/rules-unit-testing` suite under
`test/security/`. Running the emulator with Android Studio JDK 25 (`D:\Mobile\jbr`)
passed 24/24 security test blocks on `demo-fitpulse`. Flutter analysis was clean
and 87/87 Flutter tests passed. `firebase.cmd deploy --only firestore:rules --project fitpulse-apiram`
released the rules to `fitpulse-apiram`. Evidence is stored outside Git under
`%USERPROFILE%\Documents\FitPulse-evidence\M05.3\`.

Following the M05.3 security review, Antigravity strengthened `firestore.rules`
(`preferredWorkoutDays` uniqueness/enums, `goal_history.targetSnapshot` metric/unit
and target checks, nearest-minute sleep rounding, strict `1..5` `sleepQuality`)
and expanded `test/security/firestore_rules.test.mjs` to 29/29 passing blocks
(74 allow, 112 deny, 186 total executed assertions) with 87/87 Flutter tests and
zero analysis issues. After owner-approved manual Console verification (Spark
no-cost plan, zero usage, and prior published rules confirmed), the corrected
`firestore.rules` (SHA-256 `DAC87B41112B54C787B0D1822A281DFCCE17101A209DB0F3E1F9B21F6FA2C6F0`)
was deployed via `firebase.cmd deploy --only firestore:rules --project fitpulse-apiram`.
Post-deployment remote ruleset source comparison remains unverified via CLI.

For M05.4, the owner approved M05.3 after supplying the published Firebase Console
rules source whose SHA-256 (`DAC87B41112B54C787B0D1822A281DFCCE17101A209DB0F3E1F9B21F6FA2C6F0`)
matched `firestore.rules`. Antigravity verified configuration consistency across
`firebase.json`, `google-services.json`, `firebase_options.dart`, Gradle, and
`pubspec.lock`; re-ran the 29/29 (`186` assertions) emulator security suite,
`flutter analyze --no-pub`, and `87/87` Flutter tests; verified online/offline
cold startup on `emulator-5554`; and confirmed an unauthenticated hosted Firestore
server read against `fitpulse-apiram` returned `permission-denied`. Evidence is
stored outside Git under `%USERPROFILE%\Documents\FitPulse-evidence\M05.4\`.

For M06.1, following owner approval of M05.4 and owner-supplied Console
configuration (Email/Password enabled, `FitPulse` sender templates, zero users),
Google Antigravity implemented offline-accessible `Terms of Service` and
`Privacy Policy` (`v1.0`) in `lib/features/legal/`, registered public routes
(`/terms-of-service`, `/privacy-policy`), connected links from Registration and
Guest `More`, and documented `docs/legal/`, `authentication_architecture.md`,
and `authentication_configuration.md`. `flutter analyze --no-pub` was clean,
91/91 Flutter tests passed (including 4 new legal widget tests), 29/29 Firestore
emulator security blocks passed, and the debug APK was verified on `emulator-5554`.
Evidence is stored under `%USERPROFILE%\Documents\FitPulse-evidence\M06.1\`.

Following owner-approved final M06.1 decisions, Antigravity updated
`lib/features/legal/data/legal_documents.dart`, `docs/legal/terms_of_service.md`,
and `docs/legal/privacy_policy.md` with confirmed developer details (`R. Apiram`,
`apiram0905@gmail.com`) and the active-account retention / manual deletion policy;
aligned `FormValidators.registrationPassword` (`8..4096` code points, untrimmed)
with the owner-verified Firebase Console password policy; recorded the Console
policy in `authentication_configuration.md` and `authentication_architecture.md`;
and added 2 unit tests (`93/93` Flutter tests passing, zero analysis issues,
`29/29` Firestore security blocks passing, debug APK verified on `emulator-5554`).

For M06.2, following owner approval of M06.1, Google Antigravity implemented
`AuthRepository` / `FirebaseAuthRepository`, `AuthSessionController`, and
`AuthErrorMapper`, and wired `RegisterScreen`, `EmailVerificationScreen`,
`AppRouter`, `FitPulseApp`, and `main.dart` for Email/Password registration and
email verification (`reload` + `getIdToken(true)`). `flutter analyze --no-pub`
was clean, 105/105 Flutter tests passed (93 existing + 12 new M06.2 tests),
1/1 Auth + Firestore Emulator integration test passed on `demo-fitpulse`, 29/29
Firestore security blocks passed, and the debug APK was verified on
`emulator-5554`. No hosted accounts were created or live emails sent. Evidence
is stored under `%USERPROFILE%\Documents\FitPulse-evidence\M06.2\`.

For M06.3, following owner approval of M06.2, Google Antigravity extended
`AuthErrorMapper`, `AuthRepository` / `FirebaseAuthRepository`, and
`AuthSessionController` with `signInWithEmailAndPassword`, `sendPasswordResetEmail`
(privacy-conscious confirmation), `authStateChanges` observation, and
account-switch state clearing; wired `LoginScreen`, `ForgotPasswordScreen`,
`ProfileSetupScreen` sign-out, and `MoreScreen` logout confirmation; and
expanded tests to 114/114 Flutter tests (105 existing + 9 new M06.3 tests),
1/1 Auth + Firestore Emulator integration test, and 29/29 Firestore security
blocks, plus Android debug APK verification on `emulator-5554`. Evidence is
stored under `%USERPROFILE%\Documents\FitPulse-evidence\M06.3\`.

For M06.4, following owner approval of M06.3, Google Antigravity implemented
`UserProfile` / `ProfileContracts` and `ProfileRepository` /
`FirestoreProfileRepository` (atomic `WriteBatch` for `users/{uid}` +
`weight_records/initial_$uid`), extended `AuthSessionController` with
completed-profile resolution and consent recovery, wired `ProfileSetupScreen`
and `MainNavigationScreen`, and expanded tests to 121/121 Flutter tests
(114 existing + 7 new M06.4 tests), 2/2 Auth + Firestore Emulator integration
tests (including atomic rollback), and 29/29 Firestore security blocks, plus
Android debug APK verification on `emulator-5554`. Evidence is stored under
`%USERPROFILE%\Documents\FitPulse-evidence\M06.4\`.

For M06.5 (**Complete — local automated & owner-hosted verified**),
following owner approval of M06.4 and owner-executed hosted Firebase testing
(12/12 hosted checkpoints verified via ChatGPT screenshots; see
`docs/development/hosted_authentication_verification.md`), Google Antigravity
fixed `BUG-AUTH-001` (clear actionable unverified email message in
`AuthSessionController.checkVerification` and `no-current-user` session-expired
mapping in `AuthErrorMapper`), verified back-navigation and Guest Mode stack
isolation (`route_guard_test.dart`), established the reusable Android UI
automation suite (`tool/android_auth_e2e.ps1`, documented in
`docs/development/android_ui_automation.md`), verified **125/125** Flutter
tests, **0** analysis issues, **29/29** Firestore security blocks (**186**
assertions), **2/2** Node Auth+Firestore emulator integration tests, and
**14/14** automated Android E2E checks on `emulator-5554` (`demo-fitpulse`),
and restored the normal `fitpulse-apiram` debug APK and Light mode. Evidence is
stored under `%USERPROFILE%\Documents\FitPulse-evidence\M06.5\`.
AI contribution: Google Antigravity assisted with defect diagnosis, regression
tests, `tool/android_auth_e2e.ps1` automation, emulator verification, and
documentation updates, all reviewed against actual tool outputs.

For M07.1 (**Complete**), following owner approval of M06 closure, Google
Antigravity established the reusable core data foundation (`FitPulseDateTime`,
`ValueValidators`, `DocumentSyncMetadata`, `RepositoryFailure`,
`RepositoryErrorMapper`, `FirestoreUserScope`, `SubscriptionBag`), created
bundled JSON libraries (`exercise_library.json` with 44 exercises,
`food_library.json` with 54 Sri Lankan & international foods with transparent
USDA / composite-estimate sources and nullable fibre, `workout_templates.json`
with 10 validated templates, and `guest_demo_data.json`), implemented typed
models, repositories, ViewModels, and offline-capable `ExerciseLibraryScreen`
and `FoodLibraryScreen` connected via Workout and Nutrition navigation,
verified **0** analysis issues, **139/139** Flutter tests, **29/29** Firestore
security blocks (**186** assertions), **2/2** Auth+Firestore emulator tests,
and offline Android UI verification on `emulator-5554` (Wi-Fi/data disabled,
Light & Dark themes), and documented the work in
`docs/development/core_data_and_libraries.md`. Evidence is stored under
`%USERPROFILE%\Documents\FitPulse-evidence\M07.1\`.
AI contribution: Google Antigravity authored the data utilities, bundled JSON
datasets, library UI/tests, and documentation, verified via automated tests
and Android emulator execution.

For M07.2 (**Complete**), following owner approval of M07.1, Google
Antigravity implemented the complete Workout Management module using MVVM,
Repository Pattern, Provider, and Material 3:
- Models (`CustomExercise`, `WorkoutPlan`, `WorkoutPlanExercise`,
  `WorkoutSession`, `WorkoutSessionExercise`, `WorkoutSetRecord`) aligned with
  the approved `users/{uid}/custom_exercises`, `workout_plans`, and
  `workout_sessions` Firestore contracts.
- `WorkoutRepository` and `FirestoreWorkoutRepository` with UID scoping,
  `includeMetadataChanges: true` sync metadata, and atomic `WriteBatch`
  `finishPlannedWorkout` updates.
- `WorkoutViewModel` with `bindSession`, `SubscriptionBag` cleanup, duplicate
  active-session/submission prevention, `Timer.periodic` rest timer, and
  Workout History statistics.
- Functional `WorkoutDashboardTab`, `ExerciseLibraryScreen` (integrated custom
  exercise CRUD + read-only bundled exercises), `WorkoutTemplatesScreen`,
  `WorkoutPlanEditorScreen`, `ActiveWorkoutScreen`, and `WorkoutHistoryScreen`,
  with Guest Mode `GuestAccessDialog` restrictions and offline
  `SyncStatusIndicator` support.
- Verified **0** analysis issues, **147/147** Flutter tests, **29/29**
  Firestore security blocks (**186** assertions), **2/2** Auth+Firestore
  emulator tests, **8/8** Android E2E Workout scenarios (`tool/android_workout_e2e.ps1`)
  on `emulator-5554` (`demo-fitpulse`), and restored the normal `fitpulse-apiram`
  debug APK and Light mode. Documented in `docs/development/workout_management.md`;
  evidence saved under `%USERPROFILE%\Documents\FitPulse-evidence\M07.2\`.
AI contribution: Google Antigravity implemented the Workout models, repository,
ViewModel, UI screens, `workout_module_test.dart`, `tool/android_workout_e2e.ps1`,
and documentation, and diagnosed/fixed dialog controller disposal, lazy
`FirestoreWorkoutRepository` binding before async Firebase initialization, and
scroll/timer automation selectors, verified against actual tool outputs.

For M07.3 (**Complete**), following owner approval of M07.2, Google
Antigravity implemented the complete Nutrition Management module using MVVM,
Repository Pattern, Provider, and Material 3:
- `NutritionCalculator` and typed models (`CustomFood`, `MealFoodItem`,
  `MealRecord`, `MealPlan`, `FavouriteFood`) aligned with `custom_foods`,
  `meal_records`, `meal_plans`, and `favourite_foods` Firestore contracts,
  preserving historical meal snapshots and unavailable (`null`) fibre.
- `NutritionRepository` and `FirestoreNutritionRepository` with lazy
  `FirebaseFirestore` resolution, `includeMetadataChanges: true` sync metadata,
  2-second offline write fallback for local persistence, and atomic `WriteBatch`
  `consumeMealPlan` with deterministic `meal_from_<mealPlanId>` IDs.
- `NutritionViewModel` with `bindSession`, `SubscriptionBag` cleanup, daily and
  7-day aggregations, and duplicate-consumption guards.
- Functional `NutritionDashboardTab`, enhanced `FoodLibraryScreen` (54 bundled
  foods + custom food CRUD + favourites), `MealRecordEditorScreen`,
  `MealPlannerScreen`, `FavouriteFoodsScreen`, and `NutritionHistoryScreen`,
  with `GuestAccessDialog` restrictions and `TickerMode` optimization in
  `MainNavigationScreen`.
- Verified **0** analysis issues, **156/156** Flutter tests, **29/29**
  Firestore security blocks (**186** assertions), **2/2** Auth+Firestore
  emulator tests, **8/8** Android E2E Nutrition scenarios (`tool/android_nutrition_e2e.ps1`)
  with Firestore Emulator document verification on `emulator-5554`, and restored
  the normal `fitpulse-apiram` debug APK and Light mode. Documented in
  `docs/development/nutrition_management.md`; evidence saved under
  `%USERPROFILE%\Documents\FitPulse-evidence\M07.3\`.
AI contribution: Google Antigravity implemented the Nutrition models,
calculator, repository, ViewModel, UI screens, `nutrition_module_test.dart`,
`tool/android_nutrition_e2e.ps1`, and documentation, and diagnosed/fixed
off-screen `IndexedStack` ticker animation timeouts, narrow-screen `Wrap`
layouts, and offline write unblocking, verified against actual tool outputs.

For M07.4 (**Complete**), following owner approval of M07.3, Google
Antigravity implemented Weight Tracking and BMI Management using MVVM,
Repository Pattern, Provider, and Material 3:
- `BmiCalculator`, `WeightProgressCalculator`, and `WeightRecord` aligned with
  `users/{uid}/weight_records/{recordId}` (`recordId`, `weightKg`,
  `heightCmSnapshot`, `recordedAt`, `recordDate`, `notes`, `createdAt`,
  `updatedAt`) and `users/{uid}.heightCm`.
- `WeightRepository` / `FirestoreWeightRepository` with lazy
  `FirebaseFirestore` resolution, `includeMetadataChanges: true` sync metadata,
  and 2-second offline fallback with `onAsyncWriteError` forwarding; plus
  `ProfileRepository.updateHeightCm` and `AuthSessionController.updateProfileHeight`.
- `WeightViewModel` with `bindSession`, `SubscriptionBag` cleanup, stale-UID
  guards, and historical BMI snapshot preservation across height updates.
- `HealthDashboardTab`, `WeightTrendChart` (`CustomPainter`),
  `BmiCalculatorScreen` (available to Guest and Authenticated users), and
  `WeightHistoryScreen`, with `GuestAccessDialog` restrictions and
  `ConfirmationDialog` delete confirmation.
- Verified **0** analysis issues, **164/164** Flutter tests, **29/29**
  Firestore security blocks (**186** assertions), **2/2** Auth+Firestore
  emulator tests, **6/6** Android E2E Weight & BMI scenarios (`tool/android_weight_e2e.ps1`)
  with Firestore document verification on `emulator-5554`, and restored the
  normal `fitpulse-apiram` debug APK and Light mode. Documented in
  `docs/development/weight_and_bmi.md`; evidence saved under
  `%USERPROFILE%\Documents\FitPulse-evidence\M07.4\`.
AI contribution: Google Antigravity implemented the Weight & BMI models,
repository, ViewModel, UI screens/chart, `weight_bmi_module_test.dart`,
`tool/android_weight_e2e.ps1`, and documentation, verified against actual
tool outputs.

For M07.5 (**Complete**), following owner approval of M07.4, Google
Antigravity implemented Water Intake Tracking and Hydration Progress using MVVM,
Repository Pattern, Provider, and Material 3:
- `HydrationCalculator` and `WaterRecord` aligned with
  `users/{uid}/water_records/{recordId}` (`recordId`, `quantityMl`,
  `recordedAt`, `recordDate`, `notes`, `createdAt`, `updatedAt`) and
  `users/{uid}/fitness_goals/goal_daily_water` (`hydration` / `water_ml` /
  `minimum`).
- `WaterRepository` / `FirestoreWaterRepository` with lazy `FirebaseFirestore`
  resolution, `includeMetadataChanges: true` sync metadata, and 2-second offline
  write fallback with `onAsyncWriteError` forwarding.
- `WaterViewModel` with `bindSession`, `SubscriptionBag` cleanup, stale-UID
  guards, per-UID `SharedPreferences` custom bottle persistence
  (`water_bottle_ml_<uid>` — documented limitation because `firestore.rules`
  does not include a custom bottle field), and 7D/30D hydration aggregations.
- `WaterDashboardScreen`, `WaterHistoryScreen`, `WaterIntakeChart`, and
  `HealthDashboardTab` integration, with `GuestAccessDialog` restrictions and
  `ConfirmationDialog` delete confirmation.
- Verified **0** analysis issues, **174/174** Flutter tests, **29/29**
  Firestore security blocks (**186** assertions), **2/2** Auth+Firestore
  emulator tests, **7/7** Android E2E Water scenarios (`tool/android_water_e2e.ps1`)
  with Firestore Emulator document verification on `emulator-5554`, and restored
  the normal `fitpulse-apiram` debug APK, Light mode, `font_scale=1.0`, and
  Wi-Fi/Data. Documented in `docs/development/water_intake_tracking.md`;
  evidence saved under `%USERPROFILE%\Documents\FitPulse-evidence\M07.5\`.
AI contribution: Google Antigravity implemented the Water Intake models,
repository, ViewModel, UI screens/chart, `water_intake_module_test.dart`,
`tool/android_water_e2e.ps1`, and documentation, and diagnosed/fixed the
PowerShell UTF-8 middle-dot selector mismatch during Android E2E automation,
verified against actual tool outputs.

For M07.6 (**Complete**), following owner approval of M07.5, Google
Antigravity implemented Sleep Tracking and Sleep Progress Analytics using MVVM,
Repository Pattern, Provider, and Material 3:
- `SleepCalculator` and `SleepRecord` aligned with
  `users/{uid}/sleep_records/{recordId}` (`recordId`, `bedtime`, `wakeUpTime`,
  `sleepDate`, `awakeDurationMinutes`, `sleepDurationMinutes`, `sleepQuality`,
  `notes`, `createdAt`, `updatedAt`) and
  `users/{uid}/fitness_goals/goal_daily_sleep` (`sleep` / `sleep_minutes` /
  `min` / `minimum`).
- Nearest-minute rounding (`(inBedMs + 30000) ~/ 60000 - awakeDurationMinutes`),
  wake-up local date attribution (`sleepDate`), overlapping-interval merge
  protection, and user-reported `1..5` quality labels.
- `SleepRepository` / `FirestoreSleepRepository` with lazy `FirebaseFirestore`
  resolution, `includeMetadataChanges: true` sync metadata, and 2-second offline
  write fallback with `onAsyncWriteError` forwarding.
- `SleepViewModel` with `bindSession`, `SubscriptionBag` cleanup, stale-UID
  guards, and 7D/30D analytics (`recordedDayCount` denominator).
- `SleepDashboardScreen`, `SleepHistoryScreen`, `SleepDurationChart`, and
  `HealthDashboardTab` integration, with `GuestAccessDialog` restrictions and
  `ConfirmationDialog` delete confirmation.
- Verified **0** analysis issues, **181/181** Flutter tests, **29/29**
  Firestore security blocks, **2/2** Auth+Firestore emulator tests, **6/6**
  Android E2E Sleep scenarios (`tool/android_sleep_e2e.ps1`) with Firestore
  Emulator document verification on `emulator-5554`, and restored the normal
  `fitpulse-apiram` debug APK, Light mode, `font_scale=1.0`, and Wi-Fi/Data.
  Documented in `docs/development/sleep_tracking.md`; evidence saved under
  `%USERPROFILE%\Documents\FitPulse-evidence\M07.6\`.
AI contribution: Google Antigravity implemented the Sleep Tracking models,
repository, ViewModel, UI screens/chart, `sleep_tracking_module_test.dart`,
`tool/android_sleep_e2e.ps1`, and documentation, and diagnosed/fixed compact
320px `Row` overflows and `FakeAsync` widget test `Future.delayed` timing,
verified against actual tool outputs.

For M07.7 (**Complete**), following owner approval of M07.6, Google
Antigravity implemented the central Fitness Goals and Daily Goal Progress module
using MVVM, Repository Pattern, Provider, and Material 3:
- `FitnessGoal`, `GoalHistoryEntry`, and `GoalCalculationEngine` aligned with
  `users/{uid}/fitness_goals/{goalId}` and `users/{uid}/goal_history/{historyId}`
  (`goalId_YYYY-MM-DD`, immutable `targetSnapshot`).
- Implemented all 10 approved metric/unit pairs across `workout`, `nutrition`,
  `hydration`, `sleep`, and `weight`, all 4 comparison types (`minimum`,
  `maximum`, `target`, `range`), and all 3 frequencies (`daily`, `weekly`,
  `long_term`).
- Implemented the signature **Daily Goal Progress** algorithm across Workout,
  Nutrition, Hydration, and Sleep (excluding Weight, paused/out-of-range goals,
  and workout rest days via `preferredWorkoutDays`; returning `N/A` when no
  categories apply; rejecting missing data for `maximum` goals).
- `GoalsRepository` / `FirestoreGoalsRepository` with lazy `FirebaseFirestore`
  resolution, `includeMetadataChanges: true`, 2-second offline fallback, and
  `onAsyncWriteError`.
- `GoalsViewModel`, reusable `DailyGoalProgressWidget`, `FitnessGoalsScreen`,
  `GoalHistoryScreen`, `MoreScreen` wiring, and cross-module goal integration
  with `HealthDashboardTab` (Weight) and `NutritionDashboardTab` (Calories),
  plus shared `goal_daily_water` and `goal_daily_sleep` documents.
- Verified **0** analysis issues, **189/189** Flutter tests, **29/29**
  Firestore security blocks, **2/2** Auth+Firestore emulator tests, Android E2E
  verification (`tool/android_goals_e2e.ps1`) on `emulator-5554` (`demo-fitpulse`),
  and restored the normal `fitpulse-apiram` debug APK, Light mode, `font_scale=1.0`,
  and Wi-Fi/Data. Documented in `docs/development/fitness_goals.md`; evidence
  saved under `%USERPROFILE%\Documents\FitPulse-evidence\M07.7\`.
AI contribution: Google Antigravity implemented the Fitness Goals models,
calculation engine, repository, ViewModel, `DailyGoalProgressWidget`, UI
screens, cross-module integrations, `fitness_goals_module_test.dart`,
`tool/android_goals_e2e.ps1`, and documentation, and diagnosed/fixed the
`RouteGuard` guest matrix for `/goals` and `Flexible` compact-layout wrapping,
verified against actual tool outputs.

For M07.8 (**Complete**), following owner approval of M07.7, Google
Antigravity implemented the complete Main Dashboard and Core Module Integration
using MVVM, Repository Pattern, Provider, and Material 3:
- `DashboardSummaryEngine` (`lib/features/dashboard/models/dashboard_summary.dart`)
  deriving Workout, Nutrition, Water, Sleep, Weight & BMI, 7-day Weekly Overview,
  and Recent Activity summaries from live module ViewModels without duplicate
  Firestore listeners.
- `QuickAddBottomSheet` (`lib/features/dashboard/widgets/quick_add_bottom_sheet.dart`)
  reusing existing validated module forms and enforcing `GuestAccessDialog` in
  Guest Mode.
- `HomeDashboardTab` (`lib/features/dashboard/views/home_dashboard_tab.dart`)
  wired into `MainNavigationScreen` with time-appropriate greeting, date
  navigation + `Today` shortcut, aggregated `SyncStatusIndicator`,
  `DailyGoalProgressWidget` integration, inline water quick-add, and resilient
  loading/error/offline states.
- Consolidated M07 core requirements audit in
  `docs/development/core_requirements_traceability.md` and architecture docs in
  `docs/development/dashboard_integration.md`.
- Verified **0** analysis issues, **192/192** Flutter tests, **29/29**
  Firestore security blocks, **2/2** Auth+Firestore emulator tests, Android E2E
  Dashboard verification (`tool/android_dashboard_e2e.ps1` including live
  `75% -> 100% -> 75%` Daily Goal Progress updates) on `emulator-5554`
  (`demo-fitpulse`), and restored the normal `fitpulse-apiram` debug APK, Light
  mode, `font_scale=1.0`, and Wi-Fi/Data. Evidence saved under
  `%USERPROFILE%\Documents\FitPulse-evidence\M07.8\`.
AI contribution: Google Antigravity implemented `DashboardSummaryEngine`,
`QuickAddBottomSheet`, `HomeDashboardTab`, `MainNavigationScreen` integration,
`main_dashboard_module_test.dart`, `tool/android_dashboard_e2e.ps1`, and M07.8
+ traceability documentation, and diagnosed/fixed `BmiCalculator.calculate`,
`WaterRecord.syncMetadata`, `'Dashboard'` / `'${cat.label} goal'` test
selectors, and `scrollUntilVisible` widget test scrolling, verified against
actual tool outputs.

For M08.1 (**Complete**), following owner approval of M07 closure, Google
Antigravity implemented Analytics and Progress Reports using MVVM, Provider, and
Material 3:
- `AnalyticsDateRange`, `AnalyticsEngine`, and reusable `ProgressReportData`
  (`lib/features/analytics/models/analytics_models.dart`) supporting 7D, 30D,
  90D, and validated Custom ranges, deterministic period comparisons, and
  summaries across Workout (including strength volume & personal bests),
  Nutrition (logged-day averages, 4/4/9 macro energy, nullable fibre), Weight
  & BMI, Water Intake, Sleep (overlap-free via `SleepCalculator`), and Goal
  History snapshots.
- `AnalyticsBarChart` (`lib/features/analytics/widgets/analytics_bar_chart.dart`)
  and `AnalyticsScreen` (`lib/features/analytics/views/analytics_screen.dart`),
  wired into `AppRoutes.analytics` and `MoreScreen` with Guest demo and offline
  cached-data indicators.
- Verified **0** analysis issues, **195/195** Flutter tests, **29/29**
  Firestore security blocks, **2/2** Auth+Firestore emulator tests, Android E2E
  Analytics verification (`tool/android_analytics_e2e.ps1`) on `emulator-5554`
  (`demo-fitpulse`), and restored the normal `fitpulse-apiram` debug APK, Light
  mode, `font_scale=1.0`, and Wi-Fi/Data. Documented in
  `docs/development/analytics_and_progress.md`; evidence saved under
  `%USERPROFILE%\Documents\FitPulse-evidence\M08.1\`.
AI contribution: Google Antigravity implemented `AnalyticsEngine`,
`ProgressReportData`, `AnalyticsBarChart`, `AnalyticsScreen`,
`analytics_module_test.dart`, `tool/android_analytics_e2e.ps1`, and M08.1
documentation, verified against actual tool outputs.

For M08.2 (**Complete**), following owner approval of M08.1, Google
Antigravity implemented Profile, Settings, Account Security, Help Centre, and
About FitPulse using MVVM, Repository Pattern, Provider, and Material 3:
- `MyProfileScreen` and `_EditProfileDialog` with dynamic age/weight/BMI
  display, field-level `FirestoreProfileRepository.updateProfile` (preserving
  immutable fields and without creating duplicate initial weight records), and
  live cross-module propagation via `AuthSessionController.updateProfileDetails`.
- `AccountSecurityScreen` and `FirebaseAuthRepository.changePassword` with
  `reauthenticateWithCredential` + `updatePassword` (`8..4096` chars), password
  recovery, and logout confirmation.
- `AppSettings`, `FirestoreSettingsRepository`, `SettingsViewModel`, and
  `ApplicationSettingsScreen` aligned with `users/{uid}/settings/preferences`,
  functionally integrating Light/Dark theme, date/time formatting, and default
  Analytics period (`7d`/`30d`/`90d`), plus M08.3 notification-preference
  preparation.
- Offline searchable `HelpCentreScreen` (12 categories), `AboutScreen`
  (`1.0.0+1`, R. Apiram, `apiram0905@gmail.com`, manual deletion process &
  disclaimers), and 4-section `MoreScreen`.
- Verified **0** analysis issues, **201/201** Flutter tests, **29/29**
  Firestore security blocks, **2/2** Auth+Firestore emulator tests, Android E2E
  verification (`tool/android_profile_settings_e2e.ps1`) on `emulator-5554`
  (`demo-fitpulse`), and restored the normal `fitpulse-apiram` debug APK, Light
  mode, `font_scale=1.0`, and Wi-Fi/Data. Documented in
  `docs/development/profile_settings_and_help.md`; evidence saved under
  `%USERPROFILE%\Documents\FitPulse-evidence\M08.2\`.
AI contribution: Google Antigravity implemented the Profile, Account Security,
Settings, Help Centre, About FitPulse, `MoreScreen` updates,
`profile_settings_help_test.dart`, `tool/android_profile_settings_e2e.ps1`, and
M08.2 documentation, verified against actual tool outputs.

For M08.3 (**Complete**), following owner approval of M08.2, Google
Antigravity implemented Local Notifications and PDF Progress Reports using
`flutter_local_notifications` (`23.2.0`), `timezone` (`0.11.2`),
`flutter_timezone` (`5.1.1`), `pdf` (`3.13.1`), `printing` (`5.15.1`), and
`path_provider` (`2.1.7`), with `compileSdk = 37` and core library desugaring
enabled in `android/app/build.gradle.kts`:
- `NotificationScheduleConfig` and `ReminderTimeUtils` for UID-scoped
  device-local schedules (`SharedPreferences`), deterministic 31-bit FNV-1a IDs,
  same-day and overnight quiet-hours skipping, and water-interval slot
  computation.
- `NotificationService`, `FlutterLocalNotificationService`,
  `FakeNotificationService`, `NotificationsViewModel`, and
  `NotificationSettingsScreen` replacing `/reminders`, supporting Android
  permission handling, seven notification channels, inexact scheduling
  (`inexactAllowWhileIdle`), workout/meal/water/sleep/goal/daily-summary
  reminders, private-by-default content, account-switch cancellation, Guest
  isolation, and `RouteGuard`-checked tap navigation.
- `PdfReportGenerator` and `ProgressReportsScreen` replacing `/reports`,
  reusing `AnalyticsEngine.buildReportData` and bundled `Inter` fonts for
  offline A4 multi-page PDF generation, preview, safe-filename save, share, and
  print interfaces, plus cached-data warnings and health/nutrition/BMI
  disclaimers.
- Verified **0** analysis issues, **213/213** Flutter tests, **29/29**
  Firestore security blocks, **2/2** Auth+Firestore emulator tests, and Android
  E2E verification (`tool/android_notifications_reports_e2e.ps1`) on
  `emulator-5554` (`demo-fitpulse`) including genuine Android test notification
  delivery (`dumpsys notification`), PDF generation/save/share/print, offline
  mode, Dark theme, and `2.0x` enlarged text. Restored the normal
  `fitpulse-apiram` debug APK, Light mode, `font_scale=1.0`, and Wi-Fi/Data.
  Documented in `docs/development/local_notifications.md` and
  `docs/development/pdf_progress_reports.md`; evidence saved under
  `%USERPROFILE%\Documents\FitPulse-evidence\M08.3\`.
AI contribution: Google Antigravity implemented the Local Notifications module,
PDF Progress Reports module, `notifications_test.dart`, `pdf_reports_test.dart`,
`tool/android_notifications_reports_e2e.ps1`, and M08.3 documentation + M08
requirements audit, verified against actual tool outputs.

For M09 (**Complete**), following owner approval of M08.3, Google Antigravity
implemented Offline Functionality, Synchronisation, Sync Centre, Logout
Pending-Write Protection, and Persistent Account Cache Isolation:
- `ConnectivityPlusService` / `FakeConnectivityService` (`connectivity_plus:
  ^7.3.2`) distinguishing `unknown`, `offline`, and `interfaceAvailable`
  without treating Wi-Fi as proof of Firebase reachability.
- `FirestoreSyncCoordinator` / `FakeSyncCoordinator`, `SyncViewModel`, and
  `SyncCentreScreen` replacing `/sync`, aggregating actual `hasPendingWrites`,
  `isFromCache`, and error state across all 8 modules (`Workout`, `Nutrition`,
  `Weight and BMI`, `Water Intake`, `Sleep Tracking`, `Fitness Goals`,
  `Profile`, `Application Settings`), plus `Sync Now` / `Retry Sync` using
  `enableNetwork()` and `waitForPendingWrites()`.
- `LogoutProtectionHelper` (`Unsynchronised Changes` dialog with `Stay Signed
  In`, `Retry Sync`, and explicit `Discard & Log Out` confirmation) wired into
  `MoreScreen` and `AccountSecurityScreen`.
- Persistent cache isolation on logout / account switch in `FitPulseApp`: stops
  all listeners first, clears in-memory state, deletes app-internal PDF
  reports, and runs `terminate()` + `clearPersistence()`.
- Fixed offline session restoration in `AuthSessionController.restoreSession()`
  and `FirestoreProfileRepository.fetchProfile()` (cached fallback while still
  rejecting `hasPendingWrites` or incomplete profiles).
- Hardened M08.3 test-notification foreground fallback with `kDebugMode` guard.
- Verified **0** analysis issues, **218/218** Flutter tests, **29/29**
  Firestore security blocks, **2/2** Auth+Firestore emulator tests, and Android
  E2E (`tool/android_offline_sync_e2e.ps1` with fail-closed emulator safety
  preflight) covering Guest offline mode, User A offline CRUD + restart +
  reconnection + emulator REST verification, User A / User B persistent cache
  isolation across offline restarts, Dark theme, and `2.0x` enlarged text.
  Restored normal `fitpulse-apiram` debug APK, Light mode, `font_scale=1.0`,
  and Wi-Fi/Data. Documented in `docs/development/offline_and_sync.md`,
  `docs/development/account_cache_isolation.md`, and
  `docs/development/offline_testing.md`; evidence saved under
  `%USERPROFILE%\Documents\FitPulse-evidence\M09\`.
AI contribution: Google Antigravity implemented the Connectivity, Sync
Coordinator, Sync Centre, Logout Protection, Persistent Cache Isolation,
offline session restoration fix, `offline_sync_test.dart`,
`tool/android_offline_sync_e2e.ps1`, and M09 documentation, verified against
actual tool outputs.

For M10 (**Complete**), following owner approval of M09, Google Antigravity
completed Final Testing, Security Verification, and Release APK Preparation
under the mandatory feature freeze:
- Hardened `FirebaseAuthRepository.reloadAndRefreshIfVerified()` to verify
  device offline status via `Connectivity().checkConnectivity()` before
  mapping reload errors to `networkRequestFailed` (removing `unknown` from
  offline cached fallback), gated the debug-only test notification button behind
  `kDebugMode`, and enforced fail-closed cache isolation in `FitPulseApp`.
- Executed final regressions: **0** analysis issues, **218/218** Flutter
  tests, **29/29** Firestore security blocks, **2/2** Auth+Firestore emulator
  tests, and **6/6** M09 Android E2E blocks (`12/12` screenshots).
- Built and verified the release APK (`flutter build apk --release --no-pub`,
  `68,800,851` bytes, SHA-256
  `31334FF5428227226953082AF75AB871752F59482884EA0BB427005A1F1EAB8E`,
  debug-key signed per `build.gradle.kts`), verified cold/warm startup
  (`5441 ms` / `30 ms`) and Guest Mode/Dark Mode/Offline Guest smoke checks on
  `emulator-5554`.
- Updated `README.md` and created `docs/development/final_testing_and_release.md`,
  `docs/development/final_test_matrix.md`, and
  `docs/development/final_requirements_audit.md`; evidence saved under
  `%USERPROFILE%\Documents\FitPulse-evidence\M10\`.
AI contribution: Google Antigravity performed the M10 security hardening, final
regressions, release APK build/verification, performance measurement, and
final documentation, verified against actual tool outputs.

# FitPulse

FitPulse is an individual university Android coursework mobile application built with **Flutter**, **Dart**, **Firebase Authentication**, and **Cloud Firestore**. It enables users to plan and log workouts, track nutrition and hydration, monitor weight/BMI and sleep, manage fitness goals with Daily Goal Progress, view analytics, configure local reminders, and export local A4 PDF progress reports—with offline support and Guest Mode exploration.

## Implemented Features
- **Authentication & Onboarding**: Email/Password registration, email verification gate, login, password recovery, password change with reauthentication, Terms of Service (`v1.0`) & Privacy Policy (`v1.0`), and atomic profile setup + initial weight creation.
- **Home Dashboard & Daily Goal Progress**: Selected-date navigation, personalised greeting, module summaries, Quick Add bottom sheet, and the signature Daily Goal Progress engine (`0%–100%` or `N/A`, excluding unconfigured/paused/rest-day/long-term weight goals).
- **Workout Management**: Bundled 40+ exercise library, 8 workout templates, custom exercise CRUD, workout plan CRUD, active workout session with rest timer, completion tracking, and workout history.
- **Nutrition Management**: Bundled 54-item food library (Sri Lankan & international), custom food CRUD, meal record CRUD, meal planning & deterministic consumption, favourite foods, and macro/calorie totals.
- **Personal Health Tracking**: Weight & BMI dashboard with historical `heightCmSnapshot` preservation, BMI calculator, Water Intake tracking with quick-add & per-UID custom bottle capacity, and Sleep tracking with nearest-minute rounding & overlap prevention.
- **Fitness Goals & Analytics**: Multi-category goal CRUD, pause/resume/complete, immutable `goal_history.targetSnapshot` records, 7D/30D/90D/Custom analytics, strength volume & personal bests, and period comparisons.
- **Profile, Settings, Help Centre & About**: Dynamic profile overview & editing, Light/Dark theme persistence, date/time/analytics-period preferences, 12-category offline searchable Help Centre, and About FitPulse.
- **Local Notifications & PDF Export**: Timezone-aware inexact local reminders (`flutter_local_notifications`), quiet hours (including overnight), private-by-default content, and offline A4 PDF progress report generation/preview/save/share/print (`pdf`, `printing`, bundled `Inter` fonts).
- **Offline Functionality, Sync Centre & Cache Isolation**: Cloud Firestore offline persistence, `ConnectivityService`, `SyncViewModel`, 8-module `SyncCentreScreen`, pending-write logout protection, and `terminate()` + `clearPersistence()` account cache isolation.
- **Guest Mode**: Local sample data for Dashboard, Analytics, Exercise/Food libraries, Workout Templates, BMI Calculator, Help Centre, and legal screens without anonymous Firebase auth or cloud writes.

## Architecture & Tech Stack
- **Architecture**: Feature-based MVVM + Repository Pattern (`lib/core/`, `lib/features/`) with `Provider` (`ChangeNotifier`), centralised `AppRouter` + `RouteGuard`, Material 3, and bundled `Inter` (400–700) fonts.
- **Dependencies**: `provider`, `shared_preferences`, `intl`, `firebase_core`, `firebase_auth`, `cloud_firestore`, `flutter_local_notifications`, `timezone`, `flutter_timezone`, `pdf`, `printing`, `path_provider`, `connectivity_plus`, `cupertino_icons`.

## Setup & Verification
1. Install Flutter (3.47.x / Dart 3.13.x), Android SDK (`compileSdk = 37`), and Node.js (for local Firestore rules tests).
2. Configure `firebase_options.dart` and `android/app/google-services.json` for your Firebase project (`com.fitpulse.fitpulse`, Spark plan, Email/Password Auth, Cloud Firestore in `asia-south1`).
3. Run static analysis & automated tests:
   - `flutter analyze --no-pub`
   - `flutter test --no-pub --reporter expanded`
4. Run local emulator security tests against `demo-fitpulse`:
   - `node test/security/firestore_rules.test.mjs`
   - `node test/security/auth_emulator_integration.test.mjs`
5. Build release APK:
   - `flutter build apk --release --no-pub`

## Known Limitations
- **Release Signing**: `android/app/build.gradle.kts` currently uses the default `debug` signing config for release builds until an owner upload keystore is configured.
- **Notifications**: Uses inexact Android scheduling (`inexactAllowWhileIdle`) without `RECEIVE_BOOT_COMPLETED` reboot restoration; Android battery management may delay scheduled reminders.
- **Cache Isolation & External PDFs**: `clearPersistence()` logically clears Firestore's local cache on logout/account switch (not forensic disk erasure); user-shared/exported external PDFs remain under OS/user control.
- **Deferred Enhancements**: Automated account deletion, profile photo upload, FCM push notifications, and AI recommendations are outside coursework scope.

## AI Contribution Acknowledgement
Developed with assistance from OpenAI Codex (M04–M05.2) and Google Antigravity (M05.3–M10) for architecture implementation, security rules verification, automated testing, Android E2E automation, and documentation, verified against actual tool outputs.

# M05.4 Backend Connection and Security Verification

## M05.3 Approval & Rules Hash Verification

- **Owner-Supplied Console Verification:** M05.3 was reviewed and approved by the owner. An independent SHA-256 check of the owner-supplied Firebase Console rules source matched the committed `firestore.rules` (`DAC87B41112B54C787B0D1822A281DFCCE17101A209DB0F3E1F9B21F6FA2C6F0`). *(Owner-supplied Console source verification; not authenticated Firebase Rules REST API verification.)*

## Firebase Configuration Consistency

Verified across `firebase.json`, `android/app/google-services.json`, `lib/firebase_options.dart`, `android/app/build.gradle.kts`, `android/settings.gradle.kts`, `pubspec.yaml`, `pubspec.lock`, and `FirebaseInitialisationService`:

- **Project ID / Number:** `fitpulse-apiram` / `818525826040`
- **Android Package / App ID:** `com.fitpulse.fitpulse` / `1:818525826040:android:1c967ada79a0b3a29b040d`
- **Dependencies:** `firebase_core: 5.3.0`, `firebase_auth: 7.2.0`, `cloud_firestore: 7.3.0`
- **Initialization:** `FirebaseInitialisationService` prevents overlapping/duplicate `Firebase.initializeApp()` calls and keeps Guest Mode and theme restoration functional on failure.

## Android Emulator & Hosted Security Verification

- **SDK Initialization (`emulator-5554`):** Online cold launch logged `FitPulse SDK ready: fitpulse-apiram 1:818525826040:android:1c967ada79a0b3a29b040d`.
- **Hosted Read-Only Check (`fitpulse-apiram`):** A temporary isolated probe on `emulator-5554` executed `FirebaseFirestore.instance.collection('m054_probe').doc('nonexistent').get(GetOptions(source: Source.server))` without authentication and received `FirebaseException` with `code = permission-denied`. No hosted documents or auth users were created.
- **Offline Startup & Connectivity Restoration:** With Wi-Fi and mobile data disabled, cold launch preserved Welcome/Guest Mode without crashing; after restoring connectivity, `FitPulse SDK ready: fitpulse-apiram ...` logged cleanly.
- **Local Emulator Security Regression (`demo-fitpulse`):** **29/29** test blocks (**74** allow, **112** deny, **186** total assertions) passed.
- **Flutter Regression:** `flutter analyze --no-pub` passed (`No issues found!`); `flutter test --no-pub --reporter expanded` passed (**87/87**).

## M06 Authentication Integration Readiness

- **Ready:** `AccessState` and `RouteGuard` ([route_guard.dart](../../lib/core/routes/route_guard.dart)) already separate `visitor`, `guest`, `verificationRequired`, `profileIncomplete`, and `eligible` states; all five auth screens (`login`, `register`, `forgot_password`, `email_verification`, `profile_setup`) and `FormValidators` are in place.
- **Remaining M06 Responsibilities:**
  - Enable Email/Password provider in Firebase Console (not enabled in M05.4).
  - Complete Terms of Service and Privacy Policy content (`termsVersion: '1.0'`) before live registration.
  - Implement Firebase Auth repository/ViewModels (registration, email verification, ID token refresh, login, password reset, session restoration, logout, and safe error mapping).
  - Implement atomic onboarding `WriteBatch` (`users/{uid}` `profileCompleted: true` + initial `weight_records/{recordId}`).
  - Enforce application-layer validation (calendar date validity, >= 18 age check, nested list schemas, sleep overlap prevention, nearest-minute sleep rounding).

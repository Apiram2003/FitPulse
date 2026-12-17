# FitPulse Authentication Integration & Testing Report (M06.5)

## 1. Scope and Status

- **Milestone:** M06.5 Final Authentication Integration and Verification
- **Status:** Complete (local automated & owner-hosted verified; see `docs/development/hosted_authentication_verification.md` and `docs/development/android_ui_automation.md`).
- **Branch:** `feature/m04-ui-foundation`
- **Firebase Project (normal/release builds):** `fitpulse-apiram` (`1:818525826040:android:1c967ada79a0b3a29b040d`)
- **Local Emulator Project:** `demo-fitpulse` (Auth `10.0.2.2:9099`, Firestore `10.0.2.2:8080`, strictly gated behind `kDebugMode && bool.fromEnvironment('USE_FIREBASE_EMULATOR')` and debug-only `android/app/src/debug/res/xml/network_security_config.xml`).
- **Firestore Rules SHA-256:** `DAC87B41112B54C787B0D1822A281DFCCE17101A209DB0F3E1F9B21F6FA2C6F0` (unchanged).

## 2. Confirmed Defects Fixed During M06.5 Review & Closure

1. **Pending/cached profile reads could bypass server confirmation (`lib/features/profile/repositories/profile_repository.dart`)**
   - `FirestoreProfileRepository.fetchProfile` previously called `get()` with default cache-fallback behaviour.
   - Fixed to use `GetOptions(source: Source.server)` and reject snapshots where `snap.metadata.hasPendingWrites == true`, ensuring cached or unconfirmed local writes cannot grant `verifiedCompletedProfile` dashboard access.
2. **Cold-start session restoration on `WelcomeScreen` (`lib/features/auth/views/welcome_screen.dart`)**
   - `WelcomeScreen` previously rendered static welcome actions without listening to `AuthSessionController` state transitions on app restart, and did not surface `recoverableError` retry controls.
   - Fixed `WelcomeScreen` to observe `AuthSessionController?`, automatically route restored sessions (`/verify-email`, `/profile-setup`, `/main`), and display `ErrorStateWidget` + `Retry` on `recoverableError` while preserving `Continue as Guest`.
3. **Debug-only emulator connectivity (`lib/core/services/firebase_initialisation_service.dart`, `android/app/src/debug/AndroidManifest.xml`, `android/app/src/debug/res/xml/network_security_config.xml`)**
   - Added a compile-time `USE_FIREBASE_EMULATOR` debug hook (`kDebugMode` required) and debug-only cleartext exception strictly for `10.0.2.2`, `127.0.0.1`, and `localhost`. Normal and release builds never connect to local emulators.
4. **BUG-AUTH-001 unverified check message & session-expired mapping (`lib/features/auth/viewmodels/auth_session_controller.dart`, `lib/features/auth/models/auth_models.dart`)**
   - Updated `AuthSessionController.checkVerification()` when `emailVerified == false` to display `"Your email is not verified yet. Please open the verification link in your inbox and try again."` while preserving resend functionality and cooldown.
   - Mapped `'no-current-user'` to `AuthExceptionCode.sessionExpired` in `AuthErrorMapper.fromFirebaseCode`.
   - Limitation: the exact hosted `"Unable to complete this request. Please try again."` error observed by the owner before email verification could not be reproduced against the local Auth Emulator (where `reload()` returned `emailVerified == false` cleanly); the hypothesised cause is a transient unmapped `FirebaseAuthException` routed to `AuthExceptionCode.unknown` on `reload()`.

## 3. Automated Regression Results

- `flutter analyze --no-pub`: **0 issues**
- `flutter test --no-pub --reporter expanded`: **125/125 passed** (121 M06.4 baseline + 2 M06.5 `WelcomeScreen` tests + 2 M06.5 `BUG-AUTH-001` & back-navigation/Guest restriction tests)
- `firestore_rules.test.mjs` (`demo-fitpulse`): **29/29 blocks**, **74 allow + 112 deny = 186 assertions** passed, **0 failed**, **0 skipped**
- `auth_emulator_integration.test.mjs` (`demo-fitpulse`): **2/2** passed (including atomic profile + initial weight batch commit and rollback)
- `tool/android_auth_e2e.ps1` (`emulator-5554` + `demo-fitpulse`): **14/14** automated end-to-end checks passed (`android-automation-results.txt`).

## 4. End-to-End Android Emulator Verification (`emulator-5554` + `demo-fitpulse`)

Synthetic test user: `Alex Rivera` (`alex.rivera.m065@example.com`, UID `Y0oUGztoc2jiDKMAaRtR4njQVySO`).

| # | Scenario | Result | Evidence / Notes |
|---|---|---|---|
| 1 | Registration | Pass | Registered via Auth Emulator (`02-email-verification.png`) |
| 2 | Invalid registration validation | Pass | Required field errors shown (`01-registration-validation.png`) |
| 3 | Verification email dispatch | Pass | `VERIFY_LINK_FOUND=True` via Auth Emulator `oobCodes` |
| 4 | Unverified account restriction | Pass | Remained gated on Verify Email screen until verified |
| 5 | Email verification action flow | Pass | `VERIFY_HTTP_STATUS=200`; transitioned to Profile Setup |
| 6 | Resend verification cooldown | Pass | `Please wait 48s before requesting another verification email.` (`03-resend-verification.png`) |
| 7 | Profile Setup (Light & Dark) | Pass | `04-profile-setup-light.png`, `05-profile-setup-dark.png` |
| 8 | Underage validation | Covered in unit/widget & rules tests | Empty-field Profile Setup validation verified in UI (`06-profile-validation.png`); underage calendar-date boundary verified in unit/widget + Firestore Rules tests (not interactively picked in Android DatePicker) |
| 9 | Consent reacceptance | Covered in unit/widget tests | Verified in `onboarding_profile_test.dart` (not triggered via mid-onboarding process kill on emulator) |
| 10 | Atomic profile & initial weight creation | Pass | `users/Y0oUGztoc2jiDKMAaRtR4njQVySO` + 1 `weight_records` doc (`13-emulator-profile-doc.json`, `14-emulator-weight-doc.json`) |
| 11 | Authenticated dashboard access | Pass | Routed to `/main` (`08-authenticated-dashboard.png`) |
| 12 | Correct authenticated user name | Pass | Header displays `Alex Rivera` |
| 13 | Logout | Pass | Confirmation dialog (`11-logout-confirmation.png`) and return to Welcome |
| 14 | Login with completed account | Pass | Signed in to `/main` (`09-login-completed.png`) |
| 15 | App restart & session restoration | Pass | `am force-stop` + relaunch auto-restored `/main` with `Alex Rivera` |
| 16 | Incorrect password handling | Pass | Generic `Invalid email or password.` error displayed |
| 17 | Password reset request | Pass | Generic confirmation shown (`10-password-recovery-confirmation.png`) |
| 18 | Password reset action & login | Pass | `RESET_CODE_FOUND=True`, reset via Auth Emulator, signed in with new password |
| 19 | Account switching | Covered in unit/widget & Node emulator tests | Verified in `auth_session_controller` tests (single synthetic user exercised on Android) |
| 20 | Guest Mode isolation | Pass | `Continue as Guest` renders `Guest` badge on `/main` (`12-guest-mode.png`) |
| 21 | Network failure & recovery | Covered in unit/widget tests | Verified in `onboarding_profile_test.dart` `WelcomeScreen` `recoverableError` test (not toggled via emulator airplane mode) |

## 5. Normal Build Restoration

- Local Firebase emulators stopped.
- Emulator Light mode restored (`ui_night_mode = 1`).
- Normal debug APK built without `USE_FIREBASE_EMULATOR` (`flutter build apk --debug --no-pub`) and installed on `emulator-5554`.
- Logcat confirmed `FitPulse SDK ready: fitpulse-apiram 1:818525826040:android:1c967ada79a0b3a29b040d` with no emulator hook active (`android-verification.txt`).

## 6. Manual Hosted Firebase Testing Checklist (Pending Owner Approval)

Do not execute against `fitpulse-apiram` until explicitly authorised by the project owner:

1. Create one owner-approved synthetic/test account in the normal `fitpulse-apiram` build.
2. Confirm actual verification email delivery from FitPulse (`noreply@...`).
3. Complete email verification link and tap **"I've verified my email"** in the app.
4. Complete Profile Setup and confirm transition to Authenticated Dashboard.
5. Verify `users/{uid}` (`profileCompleted: true`, `termsVersion: "1.0"`, server `termsAcceptedAt`) and `users/{uid}/weight_records/initial_{uid}` in Firebase Console.
6. Test Logout, Login, and cold app restart session restoration.
7. Trigger Forgot Password, confirm password-reset email delivery, reset password, and sign in with the new password.
8. Safely delete the test user in Firebase Auth Console and delete its `users/{uid}` and `weight_records` documents in Firestore Console.

# M06.2 Registration and Email Verification

## Implemented Components

- **Models & Error Mapping ([auth_models.dart](../../lib/features/auth/models/auth_models.dart)):** `AuthUserSnapshot`, `RegistrationResult`, `AuthExceptionCode`, `AuthFailure`, and `AuthErrorMapper` (safe, privacy-conscious error messages without exposing raw Firebase exceptions, tokens, or passwords).
- **Repository ([auth_repository.dart](../../lib/features/auth/repositories/auth_repository.dart)):** `AuthRepository` interface and `FirebaseAuthRepository` implementing `createUserWithEmailAndPassword` (untrimmed password, trimmed email), `updateDisplayName`, `sendEmailVerification`, `reload` + forced `getIdToken(true)` when verified, and `signOut`. If `updateDisplayName` or `sendEmailVerification` fails after account creation, the created user is still returned with `verificationEmailSent = false` and a warning so the app transitions to `EmailVerificationScreen` without creating duplicate accounts.
- **Session Controller ([auth_session_controller.dart](../../lib/features/auth/viewmodels/auth_session_controller.dart)):** Implements the seven `AuthSessionStatus` states (`initialising`, `unauthenticated`, `guest`, `authenticatedUnverified`, `verifiedIncompleteProfile`, `verifiedCompletedProfile`, `recoverableError`), maps `AccessState` for `RouteGuard`, enforces a 60-second verification resend cooldown, prevents duplicate submissions (`isBusy`), and protects against stale async completions via `_generation` counters.
- **UI Wiring:**
  - [register_screen.dart](../../lib/features/auth/views/register_screen.dart): Validates full name, email, 8–4096 char untrimmed password, confirmation, and mandatory Terms v1.0 acceptance; navigates to `/verify-email` on success.
  - [email_verification_screen.dart](../../lib/features/auth/views/email_verification_screen.dart): Displays current user email, supports `"I've verified my email"` (`reload` + `getIdToken(true)` -> `/profile-setup`), `"Resend Verification Email"` (with cooldown), and `"Return to Sign In"` (safe `signOut`).

## Verification Summary

- **Flutter Analysis:** `flutter analyze --no-pub` — zero issues.
- **Flutter Tests (Fake Repository + Widget):** **105/105** passed (`93` existing + `12` new tests in [registration_verification_test.dart](../../test/features/auth/registration_verification_test.dart)).
- **Auth + Firestore Emulator Integration (`demo-fitpulse`):** **1/1** passed ([auth_emulator_integration.test.mjs](../../test/security/auth_emulator_integration.test.mjs)) — verified registration, unverified Firestore write denial, `sendEmailVerification` + `applyActionCode`, token refresh, and verified incomplete profile creation.
- **Firestore Security Regression (`demo-fitpulse`):** **29/29** blocks (`186` assertions) passed.
- **Hosted Firebase Limitation:** No hosted accounts were created and no live verification emails were sent during M06.2. Live email delivery and hosted password-policy enforcement require separate owner-approved manual testing.

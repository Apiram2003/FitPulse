# M06.3 Login, Password Recovery and Session Management

## Implemented Components

- **Error Mapping ([auth_models.dart](../../lib/features/auth/models/auth_models.dart)):** Added `AuthExceptionCode.invalidCredentials` mapping `wrong-password`, `user-not-found`, and `invalid-credential` to `'Invalid email or password.'` without disclosing account existence.
- **Repository ([auth_repository.dart](../../lib/features/auth/repositories/auth_repository.dart)):** Added `signInWithEmailAndPassword` (trimmed email, untrimmed password, anonymous rejection, forced `getIdToken(true)` when verified) and `sendPasswordResetEmail` (treats `user-not-found` as a privacy-conscious no-op while surfacing network/rate-limit/invalid-email failures).
- **Session Management ([auth_session_controller.dart](../../lib/features/auth/viewmodels/auth_session_controller.dart)):**
  - `signIn`: prevents duplicate submissions, checks Firebase readiness, clears prior user-scoped in-memory state on account switch, routes unverified users to `authenticatedUnverified` and verified users to `verifiedIncompleteProfile` (pending M06.4 profile resolution).
  - `sendPasswordReset`: shows `'If an account exists for this email address, password reset instructions will be sent.'` on success, or safe retryable error on failure.
  - `authStateChanges` observer: clears session if Firebase session drops or expires while ignoring Guest Mode and busy transitions; cancelled cleanly in `dispose()`.
  - Generation counter (`_generation`) discards stale async completions after `signOut()` or `enterGuest()`.
- **UI Wiring:**
  - [login_screen.dart](../../lib/features/auth/views/login_screen.dart): Email + untrimmed password validation (`FormValidators.loginPassword`, no registration complexity rules), loading/error states, and state-based navigation.
  - [forgot_password_screen.dart](../../lib/features/auth/views/forgot_password_screen.dart): Email validation, loading/error states, generic confirmation, and return-to-login.
  - [profile_setup_screen.dart](../../lib/features/auth/views/profile_setup_screen.dart) & [more_screen.dart](../../lib/features/settings/views/more_screen.dart): Authenticated `Sign Out` / `ConfirmationDialog` logout resetting stack to Welcome.

## Verification & Limitations

- **Flutter Analysis:** Zero issues (`flutter analyze --no-pub`).
- **Flutter Tests (Fake Repository + Widget):** **114/114** passed (`105` existing + `9` new M06.3 tests in [login_recovery_session_test.dart](../../test/features/auth/login_recovery_session_test.dart)).
- **Auth + Firestore Emulator Integration (`demo-fitpulse`):** **1/1** passed ([auth_emulator_integration.test.mjs](../../test/security/auth_emulator_integration.test.mjs)) covering registration, verification, wrong-password rejection, verified sign-in, password reset OOB dispatch, and sign-out.
- **Firestore Security Regression (`demo-fitpulse`):** **29/29** blocks (`186` assertions) passed.
- **Cache Isolation Note:** `signOut()` clears in-memory auth state; full Firestore persistent local cache isolation across account switches remains scheduled for **M09**.
- **Hosted Limitation:** No hosted accounts or live password-reset emails were sent during M06.3.

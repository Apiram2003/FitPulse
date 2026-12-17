# FitPulse Authentication Architecture · M06.1

## MVVM + Repository Responsibilities (M06.2–M06.5)

- **Firebase Authentication Data Source:** Wraps `FirebaseAuth` SDK calls (`createUserWithEmailAndPassword`, `signInWithEmailAndPassword`, `sendEmailVerification`, `reload`, `getIdToken(true)`, `sendPasswordResetEmail`, `signOut`, `authStateChanges`). Never logs tokens or passwords.
- **Authentication Repository:** Coordinates Auth data source + profile status check (`users/{uid}`), maps Firebase exceptions to safe user-facing messages (preventing account enumeration on login/reset), and exposes typed auth results.
- **Profile Onboarding Repository:** Creates/resumes `users/{uid}` (only after `email_verified == true`) and executes the atomic `WriteBatch` committing `users/{uid}` (`profileCompleted: true`, `termsVersion: '1.0'`, server `termsAcceptedAt`) and initial `weight_records/{recordId}`.
- **Session State Management (`ChangeNotifier`):** Holds the authoritative `AuthSessionState`, prevents duplicate submissions, handles expired/invalid sessions safely, and clears user-scoped state on sign-out.
- **Authentication ViewModels:** Validate inputs via `FormValidators`, invoke repository actions, expose loading/error/success states, and never persist plaintext passwords.
- **Route Guards & UI:** `AppRouter` derives `AccessState` from `AuthSessionState` and enforces `RouteGuard.allows(route, state)` (client-side UX control; Firestore Security Rules remain authoritative).

## Authentication States

1. `initialising` — Restoring session / checking Firebase readiness.
2. `unauthenticated` — Visitor on Welcome/Login/Register/Forgot Password/Legal.
3. `guest` — Local Guest Mode (no Firebase Anonymous Auth, no Firestore reads/writes).
4. `authenticatedUnverified` — Signed in with Firebase Auth, `email_verified == false` -> routed to `/verify-email`.
5. `verifiedIncompleteProfile` — `email_verified == true`, `users/{uid}` missing or `profileCompleted != true` -> routed to `/profile-setup`.
6. `verifiedCompletedProfile` — `email_verified == true && profileCompleted == true` -> eligible for `/main` and personal features.
7. `recoverableError` — Auth/network/profile fetch failure; never treated as authenticated.

## Implementation Status (M06.2–M06.5)

- Implemented `AuthRepository` / `FirebaseAuthRepository`, `ProfileRepository` / `FirestoreProfileRepository`, `AuthSessionController` (7 states, profile resolution, `authStateChanges` observer, generation-guarded async safety, 60s resend cooldown, account-switch state clearing), and `AuthErrorMapper`.
- Wired `RegisterScreen`, `EmailVerificationScreen`, `LoginScreen`, `ForgotPasswordScreen`, `ProfileSetupScreen` (atomic `WriteBatch` onboarding + consent recovery + sign-out), `MainNavigationScreen`, `MoreScreen` logout confirmation, `AppRouter`, `FitPulseApp`, and `main.dart`.
- **M06.5 Hardening & Closure:** `FirestoreProfileRepository.fetchProfile` enforces `Source.server` and rejects `hasPendingWrites`; `WelcomeScreen` auto-navigates on cold-start `restoreSession()` completion and surfaces `recoverableError` retry controls; `BUG-AUTH-001` clarified the unverified email message (`"Your email is not verified yet. Please open the verification link in your inbox and try again."`) and mapped `no-current-user` to `sessionExpired`; debug-only `USE_FIREBASE_EMULATOR` hook and `tool/android_auth_e2e.ps1` established for isolated Android E2E regression testing.
- M06 is closed locally and owner-hosted verified; Firestore persistent cache isolation (`M09`) and personal CRUD (`M07`) remain scheduled for subsequent milestones.

## Security Contracts

- **Registration:** Minimum 8 and maximum 4096 characters in app validation (`FormValidators.registrationPassword`, without trimming), aligned with the owner-verified Firebase Console password policy (Require enforcement, 8..4096, complexity toggles disabled).
- **Verification & Token Refresh:** After email verification, call `user.reload()` and `user.getIdToken(true)` so `request.auth.token.email_verified == true` propagates to Firestore Rules.
- **No Early Personal Writes:** No personal Firestore documents may be created before `email_verified == true`.
- **Offline Limitations:** Account creation, sign-in, email verification, and password reset require network connectivity; existing session restoration may rely on cached Auth state until token refresh.

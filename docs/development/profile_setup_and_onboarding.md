# M06.4 Profile Setup, Firestore Persistence and Secure Onboarding

## Implemented Components

- **Profile Model & Contracts ([user_profile.dart](../../lib/features/profile/models/user_profile.dart)):** `UserProfile` and `ProfileContracts` enforcing `users/{uid}` and `weight_records/{recordId}` field contracts, `snake_case` enum values, `YYYY-MM-DD` / `HH:mm` formatters, and deterministic `initial_$uid` weight record IDs.
- **Profile Repository ([profile_repository.dart](../../lib/features/profile/repositories/profile_repository.dart)):** `ProfileRepository` and `FirestoreProfileRepository` implementing:
  - `fetchProfile(uid)`: distinguishes missing profile (`null`) from `ProfileFailure` (network/permission error).
  - `completeOnboarding(...)`: atomically commits `users/{uid}` (`profileCompleted: true`, `termsVersion: '1.0'`, server `termsAcceptedAt`/`createdAt`/`updatedAt`) and `users/{uid}/weight_records/initial_$uid` in one Firestore `WriteBatch` (preserving `createdAt` & `termsAcceptedAt` when resuming an incomplete profile, and never overwriting an already-completed profile).
- **Session & Routing ([auth_session_controller.dart](../../lib/features/auth/viewmodels/auth_session_controller.dart)):**
  - Resolves `verifiedIncompleteProfile` vs `verifiedCompletedProfile` via `ProfileRepository.fetchProfile(uid)` after `reloadAndRefreshIfVerified()`.
  - Enters `recoverableError` on profile-read failure instead of treating errors as missing profiles.
  - Requires explicit Terms & Privacy `v1.0` reacceptance if `termsAcceptedInSession == false` (e.g. after app restart or resumed onboarding).
- **UI Wiring:**
  - [profile_setup_screen.dart](../../lib/features/auth/views/profile_setup_screen.dart): Prefills authenticated `fullName`, shows read-only verified email, enforces >= 18 calendar age, optional gender/days/time, positive finite height & weight, consent recovery checkbox when needed, loading/error states, and `Sign Out`.
  - [main_navigation_screen.dart](../../lib/features/dashboard/views/main_navigation_screen.dart): Displays the authenticated user's name for `AccessState.eligible` and honest empty states without guest sample data.

## Verification Summary

- **Flutter Analysis:** Zero issues (`flutter analyze --no-pub`).
- **Flutter Tests (Fake Repositories + Widget):** **121/121** passed (`114` existing + `7` new tests in [onboarding_profile_test.dart](../../test/features/profile/onboarding_profile_test.dart), including concurrent `start()` + `restoreSession()` race verification).
- **Auth + Firestore Emulator Integration (`demo-fitpulse`):** **2/2** passed ([auth_emulator_integration.test.mjs](../../test/security/auth_emulator_integration.test.mjs)), verifying atomic `WriteBatch` onboarding, atomic rollback on invalid weight (`weightKg: 0`), and cross-user denial.
- **Firestore Security Regression (`demo-fitpulse`):** **29/29** blocks (`186` assertions) passed.
- **Hosted Limitation:** No hosted accounts or Firestore documents were created during M06.4; end-to-end hosted verification is scheduled for M06.5.

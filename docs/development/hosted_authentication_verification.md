# FitPulse Hosted Authentication Verification (M06.5)

## 1. Execution Attribution

- **Project:** FitPulse (`fitpulse-apiram`, `1:818525826040:android:1c967ada79a0b3a29b040d`)
- **Executed by:** Project owner manually on the hosted Firebase project (`fitpulse-apiram`), with screenshots reviewed in ChatGPT.
- **Note:** These 12 checkpoints were executed by the owner, not by the AI agent.

## 2. Owner-Executed Hosted Checkpoints (12/12 Verified)

1. Application startup on `fitpulse-apiram`.
2. Registration using a real test email.
3. Actual verification email delivery.
4. Unverified account restriction (remained on Email Verification screen; surfaced `BUG-AUTH-001` before fix).
5. Email verification through Firebase browser action handler.
6. Profile setup and successful onboarding.
7. Hosted Firestore profile and initial weight persistence.
8. Authenticated Dashboard navigation.
9. Logout and successful re-login.
10. Online session restoration after reopening the application.
11. Password recovery, actual reset email delivery, password change, old password rejection, and successful new password login.
12. Guest Dashboard access and personal Profile access restriction.

## 3. Hosted Firestore Console Findings

- One test user profile document under `users/{uid}`:
  - `profileCompleted: true`
  - `termsVersion: "1.0"`
  - Server-generated audit timestamps (`termsAcceptedAt`, `createdAt`, `updatedAt`)
  - `heightCm: 175`
  - `preferredWorkoutDays`: Monday, Wednesday, Friday (`["mon", "wed", "fri"]`)
  - `preferredWorkoutTime`: `"18:00"`
  - Approved snake_case enum values
- One deterministic initial weight document under `users/{uid}/weight_records` (`70` kg).

## 4. Guest Mode Hosted Findings

- Guest identity displayed instead of the previously signed-in user's name.
- Personal features display lock icons.
- Selecting Profile opens the **Account required** dialog with **Create Account**, **Sign In**, and **Continue as Guest**.

## 5. Evidence Inventory & Missing Local Files

Hosted screenshots were supplied by the owner in ChatGPT, not saved into `%USERPROFILE%\Documents\FitPulse-evidence\M06.5\`. Expected local filenames not present on disk (not fabricated):
- `hosted-01-registration-and-email.png`
- `hosted-02-unverified-bug-auth-001.png`
- `hosted-03-email-verified-profile-setup.png`
- `hosted-04-firestore-profile-and-weight.png`
- `hosted-05-authenticated-dashboard.png`
- `hosted-06-password-recovery-and-relogin.png`
- `hosted-07-guest-account-required.png`

## 6. Known Limitations

- Full Firestore persistent offline cache isolation across account switches remains scheduled for M09.
- Personal fitness module dashboards remain honest empty/in-development states until M07.
- Automated account deletion is not implemented in M06.

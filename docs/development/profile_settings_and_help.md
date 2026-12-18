# FitPulse M08.2 – Profile, Settings & Help Centre

## Overview

M08.2 delivers My Profile & Profile Editing, Account Security (reauthenticated password change & recovery), Application Settings (`users/{uid}/settings/preferences`), an organized More screen, an offline searchable Help Centre (12 categories), and About FitPulse / Privacy information.

## Architecture & Data Contracts

- **Profile & Account Security**:
  - `lib/features/profile/views/my_profile_screen.dart` (`MyProfileScreen`, `_EditProfileDialog`) displays dynamically calculated age, latest weight, and BMI alongside mutable profile fields (`fullName`, `dateOfBirth`, `gender`, `heightCm`, `fitnessObjective`, `experienceLevel`, `activityLevel`, `workoutLocation`, `preferredWorkoutDays`, `preferredWorkoutTime`).
  - `FirestoreProfileRepository.updateProfile` updates only mutable fields + `updatedAt` via field-level `update()`, preserving `uid`, `createdAt`, `profileCompleted`, `termsVersion`, `termsAcceptedAt`, `email`, and never creating another initial weight record.
  - `AuthSessionController.updateProfileDetails` propagates updates immediately to Home Dashboard greeting, More screen, Weight/BMI, Fitness Goals rest days, and Analytics identity without restarting the app.
  - `lib/features/profile/views/account_security_screen.dart` (`AccountSecurityScreen`) uses `FirebaseAuthRepository.changePassword` (`EmailAuthProvider.credential` + `reauthenticateWithCredential` + `updatePassword`, `8..4096` chars) without storing or logging passwords.
- **Application Settings & Functional Integration**:
  - `lib/features/settings/models/app_settings.dart` (`AppSettings`, `NotificationPreferencesModel`, `QuietHoursModel`) matches `users/{uid}/settings/preferences` in `firestore.rules`.
  - `lib/features/settings/repositories/settings_repository.dart` (`SettingsRepository`, `FirestoreSettingsRepository`) + `lib/features/settings/viewmodels/settings_viewmodel.dart` (`SettingsViewModel`) manage account-scoped Firestore preferences and local `SharedPreferences` (for Guest Mode and startup formatting).
  - Functional integration: `ThemeViewModel` syncs Light/Dark mode; `SettingsViewModel.formatIsoDate` / `formatTime` format dates (`yyyy-MM-dd` / `dd/MM/yyyy`) and times (`24h` / `12h`) in `HomeDashboardTab` and `MyProfileScreen` without altering stored `YYYY-MM-DD` Firestore values; `AnalyticsScreen` initializes its period from `SettingsViewModel.defaultAnalyticsPeriodEnum`.
  - Notification preferences, quiet hours, and notification privacy are persisted for M08.3 preparation; active Android notification scheduling remains M08.3.
- **Help Centre, About & More**:
  - `lib/features/settings/views/help_centre_screen.dart` (`HelpCentreScreen`): 12-category offline searchable FAQ with expandable answers and navigation links.
  - `lib/features/settings/views/about_screen.dart` (`AboutScreen`): version `1.0.0+1`, developer `R. Apiram`, contact `apiram0905@gmail.com`, manual account/data deletion process, and disclaimers.
  - `lib/features/settings/views/more_screen.dart`: organized into `Personal`, `Preferences`, `Support and Information`, and `Account` sections.

## Verification Summary

- `flutter analyze --no-pub`: **0** issues.
- `flutter test --no-pub --reporter expanded`: **201/201** passed (including `test/features/settings/profile_settings_help_test.dart`).
- `firestore_rules.test.mjs` (`demo-fitpulse`): **29/29** security blocks passed.
- `auth_emulator_integration.test.mjs` (`demo-fitpulse`): **2/2** passed.
- `tool/android_profile_settings_e2e.ps1` on `emulator-5554` (`demo-fitpulse`): verified Guest restrictions, Help Centre, About FitPulse, Profile Overview/Edit/Validation, Password Change, Application Settings, Light/Dark theme, offline profile & pending settings sync, and **25** screenshots under `%USERPROFILE%\Documents\FitPulse-evidence\M08.2\`.

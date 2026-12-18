# M10 Final Coursework Requirements Audit

## Audit Limitation
The original external university coursework specification PDF/document was not present in `D:\Projects\FitPulse` or `D:\3. Mobile Appilication Development`. This audit traces against the approved M01–M09 coursework requirements documented in `AGENTS.md` and `docs/development/`.

## Coursework Compliance Matrix

| Requirement Area | Classification | Mandatory / Optional | Verification & Notes |
| --- | --- | --- | --- |
| Flutter mobile application (Android `com.fitpulse.fitpulse`) | Implemented and verified | Mandatory | Material 3, bundled `Inter` fonts, Light/Dark themes, `flutter analyze` & release APK verified. |
| Health and Fitness application category | Implemented and verified | Mandatory | Workout, Nutrition, Weight/BMI, Water, Sleep, Goals, Analytics, Reports, Reminders. |
| Minimum required functional screens | Implemented and verified | Mandatory | Welcome, Auth (5 screens), 5-tab Main Navigation, Module Dashboards/Histories, Goals, Analytics, Reports, Sync Centre, Profile, Settings, Help, About, Legal. |
| Backend integration (Firebase Auth + Cloud Firestore) | Implemented and verified | Mandatory | Spark plan `fitpulse-apiram`, `asia-south1`, Email/Password Auth, 14 logical subcollections under `users/{uid}`, `firestore.rules` (SHA-256 `DAC87B41...`). |
| CRUD functionality across core modules | Implemented and verified | Mandatory | Workout, Nutrition, Weight, Water, Sleep, Goals, Profile & Settings CRUD verified via unit/widget/security/E2E suites. |
| Custom UI components & Material 3 design system | Implemented and verified | Mandatory | `AppButton`, `AppCard`, `SyncStatusIndicator`, `DailyGoalProgressWidget`, `AnalyticsBarChart`, `QuickAddBottomSheet`, `GuestAccessDialog`. |
| State management & MVVM + Repository architecture | Implemented and verified | Mandatory | `Provider` + `ChangeNotifier` ViewModels, abstract & Firestore repositories, `SubscriptionBag`. |
| Input validation & error handling | Implemented and verified | Mandatory | Form validators, `ValueValidators`, `AuthErrorMapper`, `RepositoryErrorMapper`, Firestore security rule enforcement (`29/29`). |
| Online & Offline functionality + Sync Centre | Implemented and verified | Mandatory | Firestore offline persistence, `ConnectivityService`, `SyncViewModel`, `SyncCentreScreen`, offline restart restoration, pending logout protection, `terminate()` + `clearPersistence()`. |
| Unique application functionality (Daily Goal Progress) | Implemented and verified | Mandatory | Dynamic `0%–100%` / `N/A` percentage across applicable categories with rest-day, paused, and missing-data exclusions. |
| Local Notifications & PDF Progress Reports | Implemented and verified (reboot deferred) | Optional / Enhancement | `flutter_local_notifications` (quiet hours, privacy, account cleanup); offline A4 PDF generation/preview/save/share/print. |
| GitHub version control | Implemented and verified | Mandatory | Clean commit history on `feature/m04-ui-foundation`, matching local/remote HEADs, `.vscode/` preserved. |
| Application testing (Unit, Widget, Security, Android E2E) | Implemented and verified | Mandatory | `218/218` Flutter tests, `29/29` security blocks, `2/2` Auth+Firestore integration tests, Android E2E suites. |
| Release APK | Implemented and verified (debug-key signed) | Mandatory | `flutter build apk --release --no-pub` built and runtime-verified on `emulator-5554`. |
| Final academic report & presentation | Pending academic deliverable | Mandatory | Scheduled for M11 / M12. |
| Automated account deletion, FCM, photo upload, AI features | Deferred optional enhancement | Optional | Intentionally excluded per coursework scope freeze. |

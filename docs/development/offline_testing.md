# M09 Offline and Synchronisation Testing

## 1. Automated Unit & Widget Tests
- [offline_sync_test.dart](file:///d:/Projects/FitPulse/test/features/sync/offline_sync_test.dart):
  - `SyncViewModel` uninitialised, offline, pending, confirmed-sync, timeout, and account-switch state transitions.
  - `RouteGuard.allows(AppRoutes.sync, ...)` Guest/Visitor/Eligible enforcement.
  - `LogoutProtectionHelper` (`Stay Signed In` / `Retry Sync` / `Discard & Log Out` flows).
  - `SyncCentreScreen` rendering all 8 modules in Dark mode at `2.0x` text scale.

## 2. Security & Auth Integration Regression
- [firestore_rules.test.mjs](file:///d:/Projects/FitPulse/test/security/firestore_rules.test.mjs) (`demo-fitpulse`): 29/29 security rule blocks.
- [auth_emulator_integration.test.mjs](file:///d:/Projects/FitPulse/test/security/auth_emulator_integration.test.mjs) (`demo-fitpulse`): 2/2 Auth + Firestore emulator tests.

## 3. Android E2E Automation
- [android_offline_sync_e2e.ps1](file:///d:/Projects/FitPulse/tool/android_offline_sync_e2e.ps1) on `emulator-5554` (`demo-fitpulse`):
  - **Fail-Closed Safety Preflight**: Verifies local Auth (`:9099`) and Firestore (`:8080`) emulators and checks `logcat` for `FitPulse EMULATOR mode active` (aborts if `fitpulse-apiram` is detected).
  - **Guest Mode Offline**: Verifies Guest Mode works with Wi-Fi and mobile data disabled and blocks Sync Centre.
  - **User A Offline CRUD, Logout Protection & Restart**: Creates a `500 ml` water record offline, verifies Sync Centre offline/pending state, verifies `Unsynchronised Changes` dialog on logout (`Stay Signed In`), force-stops and restarts the app offline, and confirms `500 ml` persists.
  - **Reconnection & Server Acknowledgement**: Re-enables Wi-Fi/Data, triggers `Sync Now`, and verifies the `water_records` document in the local Firestore emulator REST API.
  - **User A / User B Cache Isolation**: Logs out User A, onboards User B, force-stops and restarts offline, confirms User B sees `0 ml` (zero User A leakage), then logs out User B and signs back in as User A to confirm User A's `500 ml` is restored.
  - **Accessibility & Themes**: Captures Dark theme and `2.0x` enlarged-text Sync Centre screenshots.

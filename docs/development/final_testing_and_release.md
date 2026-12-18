# M10 Final Testing, Performance and Release APK Verification

## 1. Release Build Configuration
- **Application Name**: `FitPulse`
- **Package Name**: `com.fitpulse.fitpulse`
- **Version**: `1.0.0+1` (`versionCode=1`, `versionName=1.0.0`)
- **SDK Levels**: `minSdk=24`, `targetSdk=36`, `compileSdk=37`
- **Build Command**: `flutter build apk --release --no-pub` (normal production `fitpulse-apiram` Firebase configuration; zero `USE_FIREBASE_EMULATOR` flags).
- **Release Hardening**:
  - `USE_FIREBASE_EMULATOR` and `SyncCoordinator` emulator hooks are gated behind `kDebugMode`.
  - `Send Test Notification (5s)` button in `NotificationSettingsScreen` is gated behind `kDebugMode` so it is excluded from release builds.
  - `FirebaseAuthRepository.reloadAndRefreshIfVerified()` checks `Connectivity().checkConnectivity()` before mapping offline reload errors to `networkRequestFailed`, preventing `AuthExceptionCode.unknown` from bypassing verified-account restrictions.
  - `FitPulseApp._syncWorkoutSession()` fails closed if `clearAccountCacheSafely()` reports `CacheIsolationStatus.failed`.

## 2. Release APK Verification
- **Artifact**: `FitPulse-v1.0.0-release.apk` (`build\app\outputs\flutter-apk\app-release.apk`)
- **Size**: `68,800,851` bytes (`65.6 MB`)
- **SHA-256**: `31334FF5428227226953082AF75AB871752F59482884EA0BB427005A1F1EAB8E`
- **Signing Status**: Signed with the Android debug keystore configured in `android/app/build.gradle.kts` (`signingConfig = signingConfigs.getByName("debug")`); not production Play-store upload-key signed.

## 3. Emulator Performance Measurements (`Pixel_8` / `emulator-5554`, `1080x2400`)
- **Cold Startup (`am start -W`, Release APK)**: `TotalTime: 5441 ms`, `WaitTime: 5528 ms`
- **Warm Startup (`am start -W`, Release APK)**: `WaitTime: 30 ms`
- **Release Runtime Check**: `Emulator Mode Flag Active: False`; Welcome screen, Guest Mode, Dark/Light themes, and offline Guest Mode verified on `emulator-5554`.
- Note: Emulator measurements reflect host-emulated x86_64 execution and do not substitute for physical-device benchmarks.

## 4. Final Regression Summary
- `flutter analyze --no-pub`: `No issues found!`
- `flutter test --no-pub --reporter expanded`: `218/218` passed
- `test/security/firestore_rules.test.mjs` (`demo-fitpulse`): `29/29` passed
- `test/security/auth_emulator_integration.test.mjs` (`demo-fitpulse`): `2/2` passed
- `tool/android_offline_sync_e2e.ps1` (`emulator-5554`): All 6 blocks passed (`12/12` screenshots + `emulator-water-doc.txt`)

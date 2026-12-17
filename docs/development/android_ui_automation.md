# FitPulse Android UI Automation Workflow

## 1. Overview

Reusable Android Emulator UI automation for FitPulse authentication and onboarding is implemented in `tool/android_auth_e2e.ps1`.

## 2. Environment & Isolation

- **Emulators:** Local Firebase Auth (`10.0.2.2:9099`) and Firestore (`10.0.2.2:8080`) under `demo-fitpulse`.
- **Debug-only routing:** Gated strictly behind `kDebugMode && bool.fromEnvironment('USE_FIREBASE_EMULATOR')` in `lib/core/services/firebase_initialisation_service.dart` and debug-only `android/app/src/debug/res/xml/network_security_config.xml` (permitting cleartext HTTP only for `10.0.2.2`, `127.0.0.1`, and `localhost`). Normal and release builds always target `fitpulse-apiram`.
- **State isolation:** Launch the test AVD with `-no-snapshot-save` so existing owner snapshots/data are never modified, and restore the normal `fitpulse-apiram` debug APK and Light mode (`ui_night_mode = 1`) afterward.

## 3. Commands

```powershell
# 1. Start local Firebase Auth + Firestore emulators (requires Java 25 at D:\Mobile\jbr)
$jbr = "D:\Mobile\jbr"; $env:JAVA_HOME = $jbr; $env:PATH = "$jbr\bin;$env:PATH"
firebase.cmd emulators:start --only auth,firestore --project demo-fitpulse

# 2. Build the debug emulator APK
flutter build apk --debug --no-pub --dart-define=USE_FIREBASE_EMULATOR=true

# 3. Run the automated E2E suite
powershell -ExecutionPolicy Bypass -File tool\android_auth_e2e.ps1

# 4. Restore normal hosted debug APK
flutter build apk --debug --no-pub
```

## 4. Automation Design & Observed Limitations

- **Fresh node bounds & condition-based polling:** `Wait-ForNode` polls `uiautomator dump` XML with XPath, supports `-ScrollOnMiss` when the soft keyboard covers lower `ScrollView` controls, and computes tap centres from live `bounds`.
- **Keyboard handling:** `Type-IntoHint` avoids `keyevent 4` (which can pop a route if the IME is already closed) and uses `ScrollOnMiss` instead.
- **Screenshots:** Captured via on-device `adb shell screencap -p` followed by `adb pull` (never PowerShell `exec-out` redirection, which corrupts binary PNGs).
- **Android secondary-user limitation:** `uiautomator dump` returned `null root node` on secondary Android users (`id > 0`) on Android 17, so automation runs in User 0 on an isolated `-no-snapshot-save` AVD.
- **Emulator-only scope:** Uses Auth Emulator `oobCodes` and Firestore Emulator REST endpoints (`Bearer owner`); never reads owner Gmail or modifies hosted `fitpulse-apiram` data.

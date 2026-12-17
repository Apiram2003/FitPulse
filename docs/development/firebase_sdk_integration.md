# M05.2 Android FlutterFire integration

## Registration and reproducibility

The baseline `9741719` matched origin on `feature/m04-ui-foundation`.
At resumption the tree already contained the M05.2 changes. The original
clean status could not be independently confirmed. Earlier evidence and
the current inventory were checked before continuing.
Firebase CLI confirmed FitPulse (`fitpulse-apiram`, number `818525826040`)
was active with zero apps. The only registration was:

```powershell
firebase.cmd apps:create ANDROID "FitPulse Android" --package-name com.fitpulse.fitpulse --project fitpulse-apiram
```

Do not repeat registration. The final inventory contains one active Android
app, `1:818525826040:android:1c967ada79a0b3a29b040d`. Neither MechanicalDB
project was targeted. The M05.1 Spark, billing and Analytics settings were
left unchanged.

FlutterFire CLI 1.5.0 matched the app. The first invocation exited 1.
The retry succeeded using the same Android-only arguments:

```powershell
& "$env:PUB_CACHE\bin\flutterfire.bat" configure --project=fitpulse-apiram --platforms=android --android-package-name=com.fitpulse.fitpulse --yes
```

Commit the generated `firebase.json`, `android/app/google-services.json`
and `lib/firebase_options.dart` so a checkout can build with `flutter pub get`
without another registration. The files agree on the project and Android app.
The Firebase client key identifies the project and does not grant data
ownership. The storage bucket string is configuration only. No service
account, CLI token, private key, signing secret or user data belongs here.
Future rules must deny access by default and enforce UID ownership.

## Dependencies

A dry run, targeted `flutter pub add` and `flutter pub get` resolved
firebase_core 5.3.0, firebase_auth 7.2.0 and cloud_firestore 7.3.0.
The generated lockfile adds ten transitive packages:

- _flutterfire_internals 1.4.0, http 1.7.0, http_parser 4.1.3, typed_data 1.4.0
- firebase_core_platform_interface 8.2.0, firebase_core_web 4.3.0
- firebase_auth_platform_interface 9.3.0, firebase_auth_web 6.5.0
- cloud_firestore_platform_interface 8.3.0, cloud_firestore_web 5.10.0

Web implementations are transitive only. There is no Web registration.
FlutterFire declared Google Services 4.3.15 once in `android/settings.gradle.kts`
and applied it in `android/app/build.gradle.kts`. The app keeps min API 24,
compile and target 36, Java 17, Kotlin, version and signing settings.

## Startup

```mermaid
flowchart TD
  A[Ensure Flutter binding] --> B[Restore ThemeViewModel]
  B --> C[Start FirebaseInitialisationService]
  C --> D[Run FitPulseApp with providers]
  C --> E[Initialise default app with generated options]
  E --> F{Project and app IDs match?}
  F -->|Yes| G[Initialised]
  E -->|Exception| H[Failed]
  F -->|No| H
  H --> I[Show safe notice above navigator]
  I -->|Retry| E
  D --> J[Welcome and local Guest Mode]
  J --> K[RouteGuard checks access]
```

The service starts without blocking local navigation. It suppresses concurrent
starts and further calls after success. Retry removes the notice while the
same navigator stays mounted. Errors stay out of UI and debug output.
Debug builds log only the verified project and app IDs on success.
Readiness grants no session. Authentication forms remain disconnected.
No backend feature runs during startup. Future operations must check readiness
and authorisation independently. SDK startup proves neither remote connectivity
nor offline persistence. M05.2 was reviewed and approved; M05.3 subsequently
provisioned `(default)` Firestore in `asia-south1` and deployed [security rules](firestore_security_rules.md)
matching the [Firestore data model](../architecture/firestore_data_model.md). M05.4 subsequently
verified configuration consistency, online/offline emulator startup, and an unauthenticated
hosted Firestore `permission-denied` response (see [backend connection verification](backend_connection_verification.md)).
Auth providers, CRUD repositories and sync remain scheduled for M06 and M07.

## Verification

Baseline analysis was clean with 83 passing tests. All existing tests remain
unchanged. Four tests in `test/core/firebase_startup_test.dart` inject controlled
initialisers to check duplicate suppression, failure and retry in Guest Mode,
protected navigation and restored dark appearance during registration.
Final analysis found no issues and all 87 tests passed.

The debug APK built in 349 seconds (344.7 seconds for assembleDebug).
Gradle installed Android Platform 34 alongside the existing SDK during
the build. No target or compile SDK setting changed. The build reported
a Java native access warning and unchecked operations in the Firestore
plugin. Pub reported eight newer versions outside constraints. The Firebase
CLI printed a Windows libuv assertion after returning the matching inventory.

Evidence is stored outside Git in `%USERPROFILE%\Documents\FitPulse-evidence\M05.2\`.
See `android-registration.txt`, `inventory.txt`, `flutterfire-configuration.txt`,
`base-analysis.txt`, `base-tests.txt`, `dependency-resolution.txt`,
`flutter-analysis.txt`, `automated-tests.txt` and `debug-build.txt`.

On emulator-5554 the debug update installed with data retained. After an
initial empty UI capture, the repeated launch showed Welcome and logged
the approved project and app IDs. Login and registration opened. Light
and Dark selections each persisted across restarts. Light was restored.
All five tabs opened as Guest and personal options remained locked.
With Wi-Fi and mobile data off and no default network, a cold launch
initialised the SDK and Guest opened Dashboard. Both connections were
re-enabled, a default network returned and More opened as Guest.
Accessibility settings were untouched. Captured screens showed no layout
errors. Filtered process logs showed no duplicate app or plugin errors.
See `firebase-initialisation.txt`, `firebase-startup.png`, `guest-navigation.png`,
`offline-startup.png`, `connectivity-restored.png` and `overview-small.png`.
Failure and retry were exercised only through injected test dependencies.

# M05.1 Firebase environment and integration plan

## Status

On 17 December 2026 the owner explicitly approved one Firebase project.
The clean resume commit e86ac7d matched origin on feature/m04-ui-foundation.
Firebase CLI login and inventory checks passed. Only `mecanicaldb` and
`mechanicaldb-939db` were listed before creation. Neither was targeted.

After checking `firebase.cmd projects:create --help`, Codex ran once:

```powershell
firebase.cmd projects:create fitpulse-apiram --display-name "FitPulse"
```

The command exited 0. After a short discovery delay, `firebase.cmd projects:list`
returned both original IDs and **FitPulse**, ID `fitpulse-apiram`, number
`818525826040`, ACTIVE. Firebase Management and Cloud Resource Manager
independently confirmed the identity and active state. No app was connected.
Analysis was clean and all 83 tests passed before and after creation.
See project-creation.txt, project-verification.txt, final-project-inventory.txt,
final-analysis.txt and final-tests.txt in the external evidence folder below.

## Verified local baseline

- Branch feature/m04-ui-foundation at c42955e matched GitHub. Git 2.56.0.windows.2.
- Flutter 3.47.6 stable, Dart 3.13.5, Node 24.15.0, npm 11.12.1.
- Android SDK build tools 36.0.0, installed platform android-37.2, accepted
  licences, emulator 37.2.12.0 and emulator-5554 running API 37.
  Flutter Doctor only flagged missing Visual Studio for Windows desktop.
- Shell Java Temurin 21.0.13. Flutter uses Android Studio JDK 25.0.3.
  Gradle 9.3.1, Android Gradle Plugin 9.1.0, Kotlin 2.4.0 and Java/JVM target 17.
- Flutter title FitPulse. Android launcher label is lowercase fitpulse.
  Both namespace and registration ID are `com.fitpulse.fitpulse`. Flutter
  defaults resolve to min API 24, compile and target API 36. Signing unchanged.
- No Firebase configuration found. No Flutter Firebase dependency installed.
  Analysis clean, 83 tests passed including guest, guards, theme restoration
  and disconnected authentication forms. No emulator UI rerun in M05.1.

## Developer tools

Both CLIs were absent. Installed globally via the [official CLI](https://firebase.google.com/docs/cli)
and [Flutter setup](https://firebase.google.com/docs/flutter/setup) methods.

```powershell
npm.cmd install -g firebase-tools@16.0.0 --no-fund --no-audit
dart pub global activate flutterfire_cli
firebase.cmd --version
& "$env:PUB_CACHE\bin\flutterfire.bat" --version
```

Verified Firebase CLI 16.0.0 and FlutterFire CLI 1.5.0. Node meets the npm
engine requirement. npm warned about deprecated transitive dependencies
including glob. Pub's bin directory is outside PATH. The full command above
works without modifying permanent PATH. No runtime upgrades or app changes.

## Owner actions and cost controls

- Cloud Billing returned HTTP 200, `billingEnabled=false` and no linked
  account. This confirms [Spark (Free)](https://firebase.google.com/docs/projects/billing/firebase-pricing-plans)
  by billing status. The console plan label was not inspected.
- Firebase [getAnalyticsDetails](https://firebase.google.com/docs/reference/firebase-management/rest/v1beta1/projects/getAnalyticsDetails)
  returned HTTP 404 NOT_FOUND, confirming no Google Analytics link.
- Authenticated browser access remains unverified. Open the
  [FitPulse overview](https://console.firebase.google.com/project/fitpulse-apiram/overview)
  with the authorised account, confirm the overview loads and check Spark
  under Usage and billing. Keep billing and Analytics disabled.
- M05.1 was reviewed and approved. See [M05.2 integration](firebase_sdk_integration.md) for the subsequent Android registration and SDK setup.
- In M05.3, the owner confirmed authenticated Firebase Console access and provisioned the `(default)` Standard Firestore Native database in `asia-south1` (Mumbai) in Production mode (Spark plan, PITR and delete protection disabled). Restrictive [security rules](firestore_security_rules.md) were tested locally and deployed to `fitpulse-apiram`. Remote indexes and authentication providers remain deferred.

## Region recommendation

Consider Mumbai (asia-south1) first for Sri Lanka, with Singapore
(asia-southeast1) and Delhi (asia-south2) as alternatives. These are
[Firestore regions](https://firebase.google.com/docs/firestore/locations).
Mumbai is geographically close. Actual network routing may favour Singapore.
Compare latency from representative Sri Lankan networks and confirm regional
availability of any future co-located services before approval. A regional
database is suitable for the planned coursework workload. Monitor reads,
writes, storage and bandwidth as usage grows. Use just the default Standard
database within [free quotas](https://firebase.google.com/docs/firestore/pricing).
Only one database per project qualifies. Location cannot be changed in place
after provisioning. No location was selected or latency measured.

## M05.2 dependency candidates

Official pub.dev stable metadata and tagged Android build defaults were
checked without adding packages or resolving a new dependency graph.

| Package | Candidate | Required core | Android defaults |
| --- | --- | --- | --- |
| [firebase_core](https://pub.dev/packages/firebase_core/versions/5.3.0) | ^5.3.0 | — | API 24 minimum, compile 34, Java 17 |
| [firebase_auth](https://pub.dev/packages/firebase_auth/versions/7.2.0) | ^7.2.0 | ^5.1.0 | API 24 minimum, compile 34, Java 17 |
| [cloud_firestore](https://pub.dev/packages/cloud_firestore/versions/7.3.0) | ^7.3.0 | ^5.1.0 | API 24 minimum, compile 34, Java 17 |

All declare Dart ^3.12.0 and Flutter >=3.44.0. Installed SDKs and application
minimums match. The core release references Firebase Android BoM 35.3.0.
Check actual resolution, native transitive requirements and Gradle build in
M05.2. No overrides. Redacted command evidence lives outside Git under
`%USERPROFILE%\Documents\FitPulse-evidence\M05.1\`.

## Architecture and security

- Provider and ChangeNotifier ViewModels consume feature repositories.
  FlutterFire services will handle Auth identity and Firestore persistence.
  Keep bundled JSON reference libraries local and Shared Preferences limited
  to non-sensitive settings. Wait for approved field contracts.
- Firebase client identifiers and [Firebase API keys](https://firebase.google.com/docs/projects/api-keys)
  identify the app and project. They grant no Firestore ownership. Review API
  restrictions and client configuration separately from private credentials.
  Never commit CLI tokens, service account keys, private API credentials,
  signing secrets or real personal test data. Ignore patterns are a safeguard,
  not a substitute for staged review. Never put passwords in Firestore.
- Start rules denied. Never enable public read/write. Require authenticated
  UID ownership under users/{uid} including each permitted subcollection.
  Require verified email and completed profile for personal operations,
  allowing only explicitly scoped onboarding actions. Test denial and
  cross-user access before deployment. RouteGuard is only a UI control.
- Use genuine Auth session changes and refreshed verification status.
  Guests remain local without anonymous Auth or personal cloud reads/writes.
  Cancel subscriptions and discard user-scoped state before account changes.
  Scope cache queries to the active UID, isolate or clear prior cached data
  before exposing another session and handle pending writes before teardown.
  Test offline sign-out, account switching and restart. Stable record IDs
  prevent duplicates. Show cached and pending states until server confirmation.

# FitPulse Firestore Security Rules · M05.3

## Architecture & Onboarding Lifecycle

[firestore.rules](../../firestore.rules) uses `rules_version = '2'` with deny-by-default fallback (`match /{document=**} { allow read, write: if false; }`).

1. **Unauthenticated, Guest, & Anonymous Auth:** Denied all reads and writes (`request.auth != null && request.auth.token.firebase.sign_in_provider != 'anonymous'`).
2. **Email Verification:** `request.auth.token.email_verified == true` is required before creating or reading `users/{uid}`; `users/{uid}.email` must match `request.auth.token.email`.
3. **Profile Completion:** Incomplete profiles (`profileCompleted == false`) may only read/update their own `users/{uid}` document. Personal fitness subcollections require `get(users/{uid}).data.profileCompleted == true`, except `weight_records` creation which also accepts `getAfter(users/{uid}).data.profileCompleted == true` for atomic onboarding completion.
4. **Privilege & Deletion Protection:** Only allowlisted fields are accepted; `uid`, `createdAt`, `termsAcceptedAt`, and document IDs are immutable; `profilePhotoPath` must be absent or `null`; `users/{uid}`, `goal_history`, and `settings/preferences` cannot be deleted by clients.

## Known Limitations & Application-Layer Responsibilities

- **Dynamic list elements:** Firestore Rules enforce list types and maximum lengths (`exercises <= 50`, `exerciseRecords <= 50`, `foodItems 1..50`, `servingSizes <= 20`, `preferredWorkoutDays <= 7`), but cannot loop over arbitrary-length arrays to validate every nested map field.
- **Calendar & age checks:** Regex (`^\d{4}-\d{2}-\d{2}$`) validates format only, not leap-year calendar validity or the >= 18 adult requirement.
- **Cross-record & derived calculations:** Overlapping `sleep_records`, meal/workout nutrition/exercise totals, and `goal_history` achievement calculations are enforced at the application layer, not by server rules.

## Local Emulator Testing (`demo-fitpulse`)

- **Setup:** Isolated Node.js test suite under `test/security/` using `@firebase/rules-unit-testing` (`^3.0.4`) and `firebase` (`^10.14.1`), executed against local `127.0.0.1:8080` (`firebase.cmd emulators:exec --only firestore --project demo-fitpulse`).
- **Results:** **29/29** test blocks passed (**74** allow assertions, **112** deny assertions, **186** total executed assertions; `0` failed, `0` skipped), covering all 30+ required scenarios across all 14 collections, plus `preferredWorkoutDays` uniqueness/enums, `goal_history.targetSnapshot` metric/unit/target validation, nearest-minute sleep rounding (`<30s`, `==30s`, `>30s`), strict `1..5` `sleepQuality`, `NaN`/`+/-Infinity`, missing required fields, and invalid server timestamps.

## Remote Deployment (`fitpulse-apiram`)

- **Owner-Approved Manual Pre-Deploy Verification:** Owner visually verified in Firebase Console that `fitpulse-apiram` is on the Spark (no-cost) plan with `(default)` Firestore usage at zero reads, writes, and deletes, and confirmed the previously published rules matched the initial M05.3 baseline. (Approved as an alternative to unavailable `gcloud`/ADC API verification; not an independent API read.)
- **Deployment:** The corrected `firestore.rules` (SHA-256: `DAC87B41112B54C787B0D1822A281DFCCE17101A209DB0F3E1F9B21F6FA2C6F0`) compiled cleanly and was released via `firebase.cmd deploy --only firestore:rules --project fitpulse-apiram` (`Deploy complete!`).
- **Remaining Limitation:** `firebase-tools@16.0.0` provides no read-only CLI command to download active ruleset source; independent post-deployment remote source comparison remains unverified via CLI and can be confirmed visually in Firebase Console -> Firestore -> Rules.

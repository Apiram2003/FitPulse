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
- **Results:** **24/24** test blocks passed (`0` failed, `0` skipped), covering unauthenticated/guest/anonymous denial, cross-user read/write/list/delete denial, unknown paths, unverified user denial, email mismatch, privilege escalation, incomplete profile restrictions, atomic onboarding + initial weight batch, and valid/invalid CRUD across all 14 collections.

## Remote Deployment (`fitpulse-apiram`)

- Deployed via `firebase.cmd deploy --only firestore:rules --project fitpulse-apiram` after local security tests and Flutter regression checks passed.
- Compilation and release to `cloud.firestore` succeeded (`Deploy complete!`).
- **Limitation:** `firebase-tools@16.0.0` does not provide a read-only CLI command to download the active rules text; post-deploy rules text inspection is via the Firebase Console (`fitpulse-apiram` -> Firestore -> Rules).

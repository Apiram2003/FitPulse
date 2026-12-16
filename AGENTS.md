# FitPulse

FitPulse is an individual university Flutter/Dart coursework project for Android.
The development deadline is 20 December 2026. Continue the existing project.
Keep the Android ID `com.fitpulse.fitpulse`.

## Scope and workflow

- Follow the user's approved milestone. Stop after verification and reporting
  until the next milestone is approved. See docs/development/milestone_log.md.
- M01 requirements, M02 environment and GitHub, M03 design, M04 Flutter UI,
  M05 Firebase, M06 authentication, M07 core CRUD, M08 additional features,
  M09 offline and sync, M10 tests and release APK, M11 documentation,
  M12 presentation and submission.
- Prioritise authentication, navigation, dashboard, workouts, nutrition,
  weight, BMI, water, sleep, goals, Firebase, offline CRUD, guest restrictions,
  validation, error handling, tests and a working release APK. Defer optional
  features until essentials work. Never activate paid services.
- Check Git status, branch, existing code and blockers first. Work from develop
  on the authorised branch. Review diffs and stage only relevant files.
  Commit and push only when authorised. Never merge into main, force-push,
  delete branches or perform destructive operations without explicit approval.
- Format changed Dart files, run Flutter analysis and relevant unit, widget,
  integration and manual checks. Build and verify on Android where applicable.
  Resolve failures and report actual evidence, limitations and unrun checks.
  Record AI contributions for coursework acknowledgement. Never invent evidence.

## Architecture and UI

Use feature-based MVVM and repositories as described in
docs/architecture/project_structure.md. Use Dart conventions for file names
(lower_snake_case), types (UpperCamelCase) and members (lowerCamelCase).
Use Provider with ChangeNotifier, centralised Flutter Navigator routes,
Shared Preferences for preferences and bundled JSON for reference data.
Never fabricate nutrition sources. Use CustomPainter, fl_chart, Flutter Local
Notifications, PDF and printing where required. Add compatible packages only
when needed.

Use Material 3, Material icons, licensed bundled Inter (400–700), light and
dark themes and the approved emerald, green and amber palette. Prefer reusable
native components. Support contrast, text scaling, responsive layouts, 16 dp
screen and card padding and minimum 48 × 48 dp targets. Preserve navigation
state and Android back behaviour across Home, Workout, Nutrition, Health and More.

Daily Goal Progress is the percentage of applicable workout, nutrition,
hydration and sleep categories achieved. Exclude unconfigured, paused and
inapplicable categories. Missing required records cannot count as achieved.
Show N/A for no applicable goals. Never present this as a medical score.

## Data and privacy

- Use Firebase Authentication and UID-owned Cloud Firestore subcollections
  under `users/{uid}` with ownership rules. Require verified email and completed
  profile for personal features. Validate input and isolate account caches.
- Wait for approved field contracts before implementing schemas or repositories.
  Use snake_case collections, camelCase fields, stable IDs, Firestore timestamps,
  local calendar dates, metric units and historical snapshots where required.
- Use Firestore offline persistence. Prevent duplicate writes and distinguish
  cached data, pending writes and confirmed sync. Never claim unverified security.
- Guests use local samples only for dashboard, libraries and analytics, plus
  BMI calculation. No anonymous Firebase auth or personal cloud access.
- Never store plaintext passwords or commit credentials, signing secrets or
  personal health data. Obtain explicit approval before Firebase deployment
  or remote database changes.

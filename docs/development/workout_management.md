# FitPulse – Workout Management Module (M07.2)

## Overview

Milestone **M07.2** implements the complete Workout Management module following FitPulse's feature-based MVVM architecture, Repository Pattern, Provider state management, and Material 3 design system.

## Architecture & Key Components

### Data Models (`lib/features/workout/models/`)
- **`CustomExercise`** (`custom_exercise.dart`): Maps to `users/{uid}/custom_exercises/{exerciseId}` using approved fields (`exerciseId`, `name`, `muscleGroup`, `trackingType`, `equipment`, `difficulty`, `description`, `notes`, `createdAt`, `updatedAt`).
- **`WorkoutPlan` & `WorkoutPlanExercise`** (`workout_plan.dart`): Maps to `users/{uid}/workout_plans/{planId}` using approved fields (`planId`, `name`, `scheduledDate`, `workoutLocation`, `difficulty`, `estimatedDurationMinutes`, `status`, `exercises`, `notes`, `sourceTemplateId`, `createdAt`, `updatedAt`) and embedded exercise snapshots.
- **`WorkoutSession`, `WorkoutSessionExercise`, & `WorkoutSetRecord`** (`workout_session.dart`): Maps to `users/{uid}/workout_sessions/{sessionId}` using approved fields (`sessionId`, `planId`, `workoutName`, `workoutDate`, `startedAt`, `completedAt`, `durationMinutes`, `status`, `exercises`, `notes`, `createdAt`, `updatedAt`) and set-by-set performance records.

### Repository (`lib/features/workout/repositories/workout_repository.dart`)
- **`WorkoutRepository`** abstract interface and **`FirestoreWorkoutRepository`** implementation.
- Uses `FirestoreUserScope` for UID-scoped subcollections and `includeMetadataChanges: true` streams to expose `DocumentSyncMetadata` (`hasPendingWrites`, `isFromCache`).
- **`finishPlannedWorkout`**: Atomically commits the `WorkoutSession` and updates the linked `WorkoutPlan.status` inside a single Firestore `WriteBatch`.
- Errors are mapped consistently via `RepositoryErrorMapper` into `RepositoryFailure`.

### ViewModel (`lib/features/workout/viewmodels/workout_viewmodel.dart`)
- **`WorkoutViewModel`** (`ChangeNotifier`) binds to `AuthSessionController` via `bindSession(userId, canUsePersonalFeatures)` and clears user-specific state and subscriptions (`SubscriptionBag`) on sign-out, account switch, or Guest Mode.
- Prevents duplicate active sessions and duplicate submissions (`isSubmitting`).
- Manages a `Timer.periodic` rest timer and computes Workout History statistics (completed count, total duration, exercise completion summaries) exclusively from active persisted sessions.

### User Interface (`lib/features/workout/views/` & `lib/core/routes/`)
- **`WorkoutDashboardTab`**: Displays today's workout plans, upcoming workouts, recent sessions, completion summary, and navigation actions.
- **`ExerciseLibraryScreen`**: Combines bundled read-only exercises (`assets/data/exercise_library.json`) with authenticated user custom exercises, supporting create/edit/delete via `_CustomExerciseDialog`.
- **`WorkoutTemplatesScreen`**: Integrates `assets/data/workout_templates.json` with difficulty/location filtering, exercise previews, and copying a template into an editable personal `WorkoutPlan`.
- **`WorkoutPlanEditorScreen`**: Supports daily/weekly plan creation, editing, copying, exercise ordering, and tracking-type-specific validation (`strength`, `bodyweight`, `cardio`, `time_based`).
- **`ActiveWorkoutScreen`**: Supports starting a planned or standalone workout, logging set-by-set reps/weight or cardio/time targets, toggling exercise completion, running the rest timer, and saving `completed`, `partially_completed`, `skipped`, or `cancelled` outcomes.
- **`WorkoutHistoryScreen`**: Supports search, date/status filters, detail inspection, permitted historical field editing (`_EditSessionDialog`), and deletion with `ConfirmationDialog`.
- **Guest Mode & Offline Support**: Guest users can browse bundled exercises and templates; personal actions open `GuestAccessDialog`. Pending offline writes display `SyncStatusIndicator`.

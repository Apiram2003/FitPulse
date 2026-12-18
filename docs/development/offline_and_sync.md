# M09 Offline Functionality, Synchronisation and Sync Centre

## 1. Architecture and Online/Offline Data Flow
FitPulse uses Cloud Firestore's built-in persistent cache (`includeMetadataChanges: true`) without introducing a separate SQLite, Hive, or duplicate fitness database.

```mermaid
flowchart LR
  UI["UI (Flutter Views & Sync Centre)"] --> VM["ViewModels (ChangeNotifier)"]
  VM --> Repo["UID-Scoped Repositories"]
  Repo --> SDK["Cloud Firestore SDK"]
  SDK --> Cache["Local Persistent Cache & Pending Writes"]
  Cache -->|"When Online"| Cloud["Firebase Cloud Firestore"]
  Cloud -->|"Server Acknowledgement"| SDK
  SDK -->|"SnapshotMetadata (hasPendingWrites, isFromCache)"| Repo
  Repo --> VM
  VM --> UI
```

## 2. Connectivity & Sync Components
- **`ConnectivityService` (`ConnectivityPlusService`, `FakeConnectivityService`)** ([connectivity_service.dart](file:///d:/Projects/FitPulse/lib/core/services/connectivity_service.dart)):
  - Distinguishes `unknown`, `offline`, and `interfaceAvailable` (`Network available (reachability unconfirmed)`). Network interface availability is never treated as proof that Firebase is reachable.
- **`SyncCoordinator` (`FirestoreSyncCoordinator`, `FakeSyncCoordinator`)** ([sync_coordinator.dart](file:///d:/Projects/FitPulse/lib/features/sync/services/sync_coordinator.dart)):
  - Executes `enableNetwork()` and `waitForPendingWrites().timeout(8s)` for manual sync/retry, and `terminate()` + `clearPersistence()` + internal PDF cleanup on account transitions.
- **`SyncViewModel`** ([sync_viewmodel.dart](file:///d:/Projects/FitPulse/lib/features/sync/viewmodels/sync_viewmodel.dart)):
  - Aggregates actual `hasPendingWrites`, `isFromCache`, and error state across all 8 modules (`Workout`, `Nutrition`, `Weight and BMI`, `Water Intake`, `Sleep Tracking`, `Fitness Goals`, `Profile`, `Application Settings`).
  - Never fabricates global pending counts or sync timestamps (`lastConfirmedSyncAt` is set only after `waitForPendingWrites()` succeeds with zero pending writes).
- **`SyncCentreScreen`** ([sync_centre_screen.dart](file:///d:/Projects/FitPulse/lib/features/sync/views/sync_centre_screen.dart)):
  - Replaces the `/sync` placeholder and displays network state, overall sync status, module breakdown, cached-data notices, and `Sync Now` / `Retry Sync` actions.

## 3. Coursework Offline Requirements Audit
- **Works Offline**: Viewing cached personal records (Workout, Nutrition, Weight/BMI, Water, Sleep, Goals, Profile, Settings), creating/editing/deleting eligible personal records, Dashboard/Analytics/Daily Goal Progress recalculation from cached records, local reminder scheduling/cancellation, offline A4 PDF generation (with cached-data warning), and Guest Mode (bundled libraries, templates, demo analytics, BMI calculator, Help Centre, legal docs).
- **Requires Internet**: New account registration, new sign-in, email verification, password recovery, password changes, and server-confirmed sync acknowledgement.
- **Pending Writes & Reconnection**: Writes use `FirestoreUserScope.generateStableId` (or deterministic IDs for initial weight `initial_profile_weight`, meal-plan consumption, and `goal_history`) and server timestamps (`FieldValue.serverTimestamp()`), preventing duplicate records on retries. Pending writes remain queued across offline restarts and sync automatically on reconnection.
- **Conflict Handling**: Concurrent multi-device updates follow Cloud Firestore last-write-wins semantics with field-level `update()` where applicable.
- **Known Limitations**: Persistent cache isolation clears all local Firestore cache on logout/account switch; user-exported external PDF copies via Share/Print are outside the app's automatic cleanup control.

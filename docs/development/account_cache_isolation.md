# M09 Persistent Account Cache Isolation and Logout Protection

## 1. Threat Model & Problem
Firebase Authentication `signOut()` does not automatically erase Cloud Firestore's on-device persistent cache. Without explicit lifecycle management, User B signing in on the same device (especially offline) or delayed asynchronous callbacks could risk observing stale cached state.

## 2. Implemented Account Transition Lifecycle
Managed in [app.dart](file:///d:/Projects/FitPulse/lib/app.dart) (`_FitPulseAppState._syncWorkoutSession`) and [sync_coordinator.dart](file:///d:/Projects/FitPulse/lib/features/sync/services/sync_coordinator.dart):
1. **Stop Listeners & Clear In-Memory State**: When `uid` changes (`_lastAuthenticatedUid != null && _lastAuthenticatedUid != uid`), every ViewModel (`Workout`, `Nutrition`, `Weight`, `Water`, `Sleep`, `Goals`, `Settings`, `Notifications`, `Sync`) is immediately bound to `uid: null`, cancelling all `SubscriptionBag` stream subscriptions and clearing in-memory lists and stale callbacks (`_sessionEpoch`).
2. **Clear Persistent Cache & Internal PDFs**: `FirestoreSyncCoordinator.clearAccountCacheSafely()` deletes app-internal `fitpulse_progress_report_*.pdf` files from `getApplicationDocumentsDirectory()`, calls `await firestore.terminate()`, and calls `await firestore.clearPersistence()` (re-applying `useFirestoreEmulator` in debug emulator builds).
3. **Fail-Closed Synchronisation**: `_pendingCacheIsolation` is awaited before binding any subsequent user's ViewModels so a fast account switch cannot race with cache clearing.

## 3. Logout Pending-Write Protection
Implemented in [logout_pending_dialog.dart](file:///d:/Projects/FitPulse/lib/features/sync/widgets/logout_pending_dialog.dart) and wired into both [more_screen.dart](file:///d:/Projects/FitPulse/lib/features/settings/views/more_screen.dart) and [account_security_screen.dart](file:///d:/Projects/FitPulse/lib/features/profile/views/account_security_screen.dart):
- If `SyncViewModel.hasAnyPendingWrites` is true, logout is intercepted with an `Unsynchronised Changes` dialog offering:
  - **Stay Signed In** (keeps session active so pending writes can sync)
  - **Retry Sync** (triggers `SyncViewModel.syncNow()` without logging out)
  - **Discard & Log Out** (requires explicit second confirmation before clearing local cache)

## 4. Limitations
- `clearPersistence()` logically clears the Firestore SDK's persistent store; FitPulse does not claim forensic/physical disk-sector erasure.
- External PDF copies saved or shared by the user outside the app sandbox remain under user/OS control.

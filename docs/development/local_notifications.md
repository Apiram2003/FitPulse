# M08.3 Local Notifications Architecture and Behaviour

## 1. Overview
FitPulse implements device-local fitness reminders using `flutter_local_notifications` (`23.2.0`), `timezone` (`0.11.2`), and `flutter_timezone` (`5.1.1`) without Firebase Cloud Messaging (FCM), Cloud Functions, paid notification services, or background isolates.

## 2. Architecture
- **`NotificationScheduleConfig` & `ReminderTimeUtils`** ([notification_schedule_config.dart](file:///d:/Projects/FitPulse/lib/features/notifications/models/notification_schedule_config.dart)):
  - Holds device-local reminder times and intervals (`workoutLeadMinutes`, `workoutFallbackTime`, `breakfastTime`, `lunchTime`, `dinnerTime`, `snackEnabled`, `snackTime`, `waterIntervalHours`, `waterStartTime`, `waterEndTime`, `sleepBedtime`, `goalReminderTime`, `dailySummaryTime`).
  - Stored per UID in `SharedPreferences` under `fitpulse_reminder_schedules_v1_<uid>`.
  - Provides `ReminderTimeUtils.stableId` (deterministic positive 31-bit FNV-1a IDs), `ReminderTimeUtils.isMinuteInQuietHours` (same-day and overnight support), and `ReminderTimeUtils.computeWaterReminderMinutes`.
- **`NotificationService` & `FlutterLocalNotificationService`** ([notification_service.dart](file:///d:/Projects/FitPulse/lib/features/notifications/services/notification_service.dart)):
  - Abstract interface with production Android implementation and `FakeNotificationService` for deterministic unit/widget tests.
  - Uses `AndroidScheduleMode.inexactAllowWhileIdle` (no `SCHEDULE_EXACT_ALARM` or battery-optimisation exemptions requested).
  - Creates seven notification channels (`fitpulse_workout`, `fitpulse_nutrition`, `fitpulse_hydration`, `fitpulse_sleep`, `fitpulse_goals`, `fitpulse_summary`, `fitpulse_test`).
- **`NotificationsViewModel`** ([notifications_viewmodel.dart](file:///d:/Projects/FitPulse/lib/features/notifications/viewmodels/notifications_viewmodel.dart)):
  - Binds to `AuthSessionController`, `SettingsViewModel`, `WorkoutViewModel`, `NutritionViewModel`, and `GoalsViewModel`.
  - Cancels all pending notifications before rescheduling to prevent duplicates, on master disable, on logout, and on account switch.
  - Blocks scheduling in Guest Mode.
- **`NotificationSettingsScreen`** ([notification_settings_screen.dart](file:///d:/Projects/FitPulse/lib/features/notifications/views/notification_settings_screen.dart)):
  - Replaces the `/reminders` placeholder and clearly distinguishes account-synchronised preferences (`users/{uid}/settings/preferences` in Firestore) from device-local reminder schedules (`SharedPreferences`).

## 3. Quiet Hours, Privacy & Android Permissions
- **Quiet Hours Policy**: Reminders whose scheduled local clock time falls inside enabled Quiet Hours (including overnight intervals such as `22:00`–`07:00`) are **skipped** rather than queued to fire together at quiet-hours end.
- **Notification Privacy**: Defaults to `'private'`. Private notifications use generic titles and bodies (`FitPulse Reminder`) and never include weight, BMI, nutrition intake, sleep duration, passwords, tokens, or private account details.
- **Android Permissions**: Requests `POST_NOTIFICATIONS` on Android 13+ when the user enables notifications. Never repeatedly prompts after denial; displays Android Settings instructions instead.
- **Notification Taps**: Payloads route through `RouteGuard.allows(payload, access)` in `FitPulseApp` (`lib/app.dart`) so unauthenticated, unverified, incomplete-profile, or guest sessions cannot bypass guards.

## 4. Known Limitations
- **Android Power Management**: Inexact scheduling (`inexactAllowWhileIdle`) may be delayed by Android Doze/battery management; scheduling success does not guarantee exact-minute delivery.
- **Device Reboot Restoration**: `RECEIVE_BOOT_COMPLETED` is not configured; reboot restoration is deferred/unverified.
- **Offline / Background Goal Check**: Goal and hydration reminders do not run background tasks when the app is closed and therefore use generic prompts without fabricating live statistics.

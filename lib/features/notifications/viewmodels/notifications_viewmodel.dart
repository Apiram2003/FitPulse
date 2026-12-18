import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../goals/models/fitness_goal.dart';
import '../../nutrition/models/meal_plan.dart';
import '../../profile/models/user_profile.dart';
import '../../settings/models/app_settings.dart';
import '../../workout/models/workout_plan.dart';
import '../models/notification_schedule_config.dart';
import '../services/notification_service.dart';

/// Coordinates UID-scoped local notification scheduling, quiet-hours filtering,
/// privacy formatting, permission checks, and account-switch cleanup.
class NotificationsViewModel extends ChangeNotifier {
  NotificationsViewModel({
    required NotificationService service,
    DateTime Function()? nowProvider,
  }) : _service = service, // ignore: prefer_initializing_formals
       _now = nowProvider ?? DateTime.now;

  static const _scheduleKeyPrefix = 'fitpulse_reminder_schedules_v1_';

  final NotificationService _service;
  final DateTime Function() _now;

  bool _isGuest = false;
  String? _uid;
  int _sessionEpoch = 0;

  bool _isLoading = false;
  bool _isScheduling = false;
  String? _errorMessage;
  String? _statusMessage;
  NotificationPermissionStatus _permissionStatus =
      NotificationPermissionStatus.notRequested;
  NotificationScheduleConfig _config = const NotificationScheduleConfig();
  List<PendingNotificationItem> _pending = const [];

  AppSettings _settings = const AppSettings();
  UserProfile? _profile;
  List<WorkoutPlan> _workoutPlans = const [];
  List<MealPlan> _mealPlans = const [];
  List<FitnessGoal> _goals = const [];

  bool get isGuest => _isGuest;
  String? get uid => _uid;
  bool get isLoading => _isLoading;
  bool get isScheduling => _isScheduling;
  String? get errorMessage => _errorMessage;
  String? get statusMessage => _statusMessage;
  NotificationPermissionStatus get permissionStatus => _permissionStatus;
  NotificationScheduleConfig get config => _config;
  List<PendingNotificationItem> get pending => List.unmodifiable(_pending);
  String get timeZoneName => _service.timeZoneName;

  Future<void> initialize({void Function(String? payload)? onTap}) async {
    await _service.initialize(onNotificationTap: onTap);
    await refreshPermissionStatus();
  }

  Future<void> refreshPermissionStatus() async {
    _permissionStatus = await _service.checkPermissionStatus();
    notifyListeners();
  }

  Future<NotificationPermissionStatus> requestPermission() async {
    _permissionStatus = await _service.requestPermission();
    if (_permissionStatus == NotificationPermissionStatus.granted) {
      _statusMessage = 'Notification permission granted.';
      await rescheduleAll();
    } else {
      _statusMessage =
          'Notifications are disabled. Enable them in Android App Settings to receive reminders.';
      notifyListeners();
    }
    return _permissionStatus;
  }

  Future<void> bindSession({
    required bool isGuest,
    required String? uid,
    AppSettings? settings,
    UserProfile? profile,
    List<WorkoutPlan>? workoutPlans,
    List<MealPlan>? mealPlans,
    List<FitnessGoal>? goals,
  }) async {
    final accountChanged = _isGuest != isGuest || _uid != uid;
    if (settings != null) _settings = settings;
    if (profile != null || accountChanged) _profile = profile;
    if (workoutPlans != null) _workoutPlans = workoutPlans;
    if (mealPlans != null) _mealPlans = mealPlans;
    if (goals != null) _goals = goals;

    if (!accountChanged) {
      if (!_isGuest && _uid != null && _uid!.isNotEmpty) {
        await rescheduleAll();
      }
      return;
    }

    _sessionEpoch++;
    final epoch = _sessionEpoch;

    // Cancel any previous user's pending reminders before switching accounts.
    await _service.cancelAllNotifications();
    if (epoch != _sessionEpoch) return;

    _isGuest = isGuest;
    _uid = uid;
    _errorMessage = null;
    _statusMessage = null;
    _pending = const [];
    _config = const NotificationScheduleConfig();

    if (_isGuest || _uid == null || _uid!.isEmpty) {
      _isLoading = false;
      notifyListeners();
      return;
    }

    _isLoading = true;
    notifyListeners();

    await _loadLocalConfig(_uid!);
    if (epoch != _sessionEpoch) return;
    _permissionStatus = await _service.checkPermissionStatus();
    if (epoch != _sessionEpoch) return;

    _isLoading = false;
    await rescheduleAll();
  }

  Future<void> updateDependencies({
    AppSettings? settings,
    UserProfile? profile,
    List<WorkoutPlan>? workoutPlans,
    List<MealPlan>? mealPlans,
    List<FitnessGoal>? goals,
  }) async {
    if (settings != null) _settings = settings;
    if (profile != null) _profile = profile;
    if (workoutPlans != null) _workoutPlans = workoutPlans;
    if (mealPlans != null) _mealPlans = mealPlans;
    if (goals != null) _goals = goals;
    if (_isGuest || _uid == null || _uid!.isEmpty) return;
    await rescheduleAll();
  }

  Future<void> _loadLocalConfig(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_scheduleKeyPrefix$uid');
      var loaded = NotificationScheduleConfig.fromJsonString(raw);
      if (raw == null &&
          _profile?.preferredWorkoutTime != null &&
          ReminderTimeUtils.isValidTime(_profile!.preferredWorkoutTime!)) {
        loaded = loaded.copyWith(
          workoutFallbackTime: _profile!.preferredWorkoutTime,
        );
      }
      _config = loaded;
    } catch (_) {
      _config = const NotificationScheduleConfig();
    }
  }

  Future<void> updateScheduleConfig(NotificationScheduleConfig next) async {
    if (_isGuest || _uid == null || _uid!.isEmpty) return;
    _config = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_scheduleKeyPrefix$_uid', next.toJsonString());
      _errorMessage = null;
    } catch (e) {
      _errorMessage = 'Could not save device reminder schedule: $e';
    }
    await rescheduleAll();
  }

  /// Rebuilds and schedules all eligible reminders for the authenticated user,
  /// cancelling previous reminders first to prevent duplicates.
  Future<void> rescheduleAll() async {
    final boundUid = _uid;
    final epoch = _sessionEpoch;
    if (_isGuest || boundUid == null || boundUid.isEmpty) {
      await _service.cancelAllNotifications();
      _pending = const [];
      notifyListeners();
      return;
    }

    _isScheduling = true;
    notifyListeners();

    try {
      await _service.initialize();
      await _service.cancelAllNotifications();
      if (epoch != _sessionEpoch) return;

      final prefs = _settings.notificationPreferences;
      if (!prefs.enabled ||
          _permissionStatus == NotificationPermissionStatus.denied ||
          _permissionStatus == NotificationPermissionStatus.disabledAtSystem) {
        _pending = await _service.pendingNotifications();
        _isScheduling = false;
        notifyListeners();
        return;
      }

      final now = _now();
      final isPrivate = _settings.notificationPrivacy != 'full';
      final quiet = _settings.quietHours;
      final scheduledKeys = <String>{};

      Future<void> scheduleOnce({
        required String category,
        required String slotKey,
        required String title,
        required String body,
        required DateTime when,
        required NotificationChannelSpec channel,
        required String payload,
        DateTimeComponents? match,
      }) async {
        final minuteOfDay = when.hour * 60 + when.minute;
        if (ReminderTimeUtils.isMinuteInQuietHours(minuteOfDay, quiet)) {
          return;
        }
        if (!when.isAfter(now)) return;
        final dedupeKey = '$category|$slotKey|${when.hour}:${when.minute}';
        if (!scheduledKeys.add(dedupeKey)) return;

        final id = ReminderTimeUtils.stableId(
          uid: boundUid,
          category: category,
          slotKey: slotKey,
        );
        await _service.scheduleZonedNotification(
          id: id,
          title: title,
          body: body,
          scheduledLocalTime: when,
          channel: channel,
          payload: payload,
          matchDateTimeComponents: match,
        );
      }

      // 1. Workout reminders (scheduled plans + preferred workout days).
      if (prefs.workoutReminders) {
        final fallbackTime = _profile?.preferredWorkoutTime ??
            _config.workoutFallbackTime;
        final fallbackMinutes = ReminderTimeUtils.toMinutes(fallbackTime) ??
            18 * 60;
        final scheduledDateSlots = <String>{};

        for (final plan in _workoutPlans) {
          if (plan.status != 'scheduled') continue;
          final planDate = FitPulseDateTime.tryParseLocalDate(
            plan.scheduledDate,
          );
          if (planDate == null) continue;
          final targetBase = DateTime(
            planDate.year,
            planDate.month,
            planDate.day,
            fallbackMinutes ~/ 60,
            fallbackMinutes % 60,
          );
          final trigger = targetBase.subtract(
            Duration(minutes: _config.workoutLeadMinutes),
          );
          if (!trigger.isAfter(now)) continue;
          scheduledDateSlots.add(plan.scheduledDate);
          await scheduleOnce(
            category: 'workout',
            slotKey: 'plan_${plan.planId}',
            title: isPrivate ? 'FitPulse Reminder' : 'Upcoming Workout',
            body: isPrivate
                ? 'You have a scheduled workout reminder. Open FitPulse to view details.'
                : '${plan.workoutName} starts in ${_config.workoutLeadMinutes} min.',
            when: trigger,
            channel: NotificationChannels.workout,
            payload: AppRoutes.main,
          );
        }

        final preferredDays = _profile?.preferredWorkoutDays ?? const [];
        for (final dayCode in preferredDays) {
          final targetWeekday = ReminderTimeUtils.weekdayFromCode(dayCode);
          if (targetWeekday == null) continue;
          final nextDate = _nextWeekdayDate(
            now,
            targetWeekday,
            fallbackMinutes ~/ 60,
            fallbackMinutes % 60,
          ).subtract(Duration(minutes: _config.workoutLeadMinutes));
          final iso = FitPulseDateTime.formatLocalDate(nextDate);
          if (scheduledDateSlots.contains(iso)) continue;
          await scheduleOnce(
            category: 'workout',
            slotKey: 'pref_$dayCode',
            title: isPrivate ? 'FitPulse Reminder' : 'Workout Day Reminder',
            body: isPrivate
                ? 'Time for your scheduled fitness activity. Open FitPulse to continue.'
                : 'Your preferred workout session is coming up.',
            when: nextDate,
            channel: NotificationChannels.workout,
            payload: AppRoutes.main,
            match: DateTimeComponents.dayOfWeekAndTime,
          );
        }
      }

      // 2. Meal reminders (Breakfast, Lunch, Dinner, optional Snack).
      if (prefs.mealReminders) {
        final plannedByCategory = <String, MealPlan>{};
        for (final p in _mealPlans) {
          if (p.status == 'planned') {
            plannedByCategory.putIfAbsent(p.mealCategory, () => p);
          }
        }

        final mealSpecs = <(String key, String label, String time)>[
          (
            'breakfast',
            'Breakfast',
            plannedByCategory['breakfast']?.plannedTime ??
                _config.breakfastTime,
          ),
          (
            'lunch',
            'Lunch',
            plannedByCategory['lunch']?.plannedTime ?? _config.lunchTime,
          ),
          (
            'dinner',
            'Dinner',
            plannedByCategory['dinner']?.plannedTime ?? _config.dinnerTime,
          ),
          if (_config.snackEnabled)
            (
              'snack',
              'Snack',
              plannedByCategory['snack']?.plannedTime ?? _config.snackTime,
            ),
        ];

        for (final spec in mealSpecs) {
          final mins = ReminderTimeUtils.toMinutes(spec.$3);
          if (mins == null) continue;
          final next = _nextTimeOfDay(now, mins ~/ 60, mins % 60);
          final hasPlanned = plannedByCategory.containsKey(spec.$1);
          await scheduleOnce(
            category: 'meal',
            slotKey: spec.$1,
            title: isPrivate ? 'FitPulse Reminder' : '${spec.$2} Reminder',
            body: isPrivate
                ? 'Time for your scheduled nutrition check-in. Open FitPulse to log.'
                : hasPlanned
                ? 'Your planned ${spec.$2.toLowerCase()} is ready to review in FitPulse.'
                : 'Remember to log your ${spec.$2.toLowerCase()} in FitPulse.',
            when: next,
            channel: NotificationChannels.nutrition,
            payload: AppRoutes.main,
            match: DateTimeComponents.time,
          );
        }
      }

      // 3. Water reminders (interval within daily window, skipping quiet hours).
      if (prefs.waterReminders) {
        final slots = ReminderTimeUtils.computeWaterReminderMinutes(
          config: _config,
          quietHours: quiet,
        );
        for (final mins in slots) {
          final next = _nextTimeOfDay(now, mins ~/ 60, mins % 60);
          final slotLabel = ReminderTimeUtils.fromMinutes(mins);
          await scheduleOnce(
            category: 'water',
            slotKey: slotLabel,
            title: isPrivate ? 'FitPulse Reminder' : 'Hydration Reminder',
            body: isPrivate
                ? 'Time for a quick hydration check-in in FitPulse.'
                : 'Take a moment to drink water and log your intake.',
            when: next,
            channel: NotificationChannels.hydration,
            payload: AppRoutes.waterDashboard,
            match: DateTimeComponents.time,
          );
        }
      }

      // 4. Sleep bedtime reminder.
      if (prefs.sleepReminders) {
        final mins = ReminderTimeUtils.toMinutes(_config.sleepBedtime);
        if (mins != null) {
          final next = _nextTimeOfDay(now, mins ~/ 60, mins % 60);
          await scheduleOnce(
            category: 'sleep',
            slotKey: 'bedtime',
            title: isPrivate ? 'FitPulse Reminder' : 'Bedtime Reminder',
            body: isPrivate
                ? 'Evening wind-down reminder from FitPulse.'
                : 'It is your scheduled bedtime reminder. Rest well.',
            when: next,
            channel: NotificationChannels.sleep,
            payload: AppRoutes.sleepDashboard,
            match: DateTimeComponents.time,
          );
        }
      }

      // 5. Goal reminders (respects goal.reminderEnabled when active goals exist).
      if (prefs.goalReminders) {
        final hasReminderGoal = _goals.any(
          (g) => g.status == GoalStatus.active && g.reminderEnabled,
        );
        if (hasReminderGoal) {
          final mins = ReminderTimeUtils.toMinutes(_config.goalReminderTime);
          if (mins != null) {
            final next = _nextTimeOfDay(now, mins ~/ 60, mins % 60);
            await scheduleOnce(
              category: 'goal',
              slotKey: 'daily_goal',
              title: isPrivate ? 'FitPulse Reminder' : 'Fitness Goal Check-in',
              body: isPrivate
                  ? 'Open FitPulse to check your active fitness goals.'
                  : 'Review your active fitness goals in FitPulse today.',
              when: next,
              channel: NotificationChannels.goals,
              payload: AppRoutes.goals,
              match: DateTimeComponents.time,
            );
          }
        }
      }

      // 6. Daily summary reminder (generic, never fabricates percentages).
      if (prefs.dailySummaryReminders) {
        final mins = ReminderTimeUtils.toMinutes(_config.dailySummaryTime);
        if (mins != null) {
          final next = _nextTimeOfDay(now, mins ~/ 60, mins % 60);
          await scheduleOnce(
            category: 'summary',
            slotKey: 'daily_summary',
            title: isPrivate ? 'FitPulse Reminder' : 'Daily Progress Summary',
            body: isPrivate
                ? 'Open FitPulse to review your daily activity.'
                : 'Open FitPulse to review today\'s workout, nutrition, and goal progress.',
            when: next,
            channel: NotificationChannels.summary,
            payload: AppRoutes.main,
            match: DateTimeComponents.time,
          );
        }
      }

      _pending = await _service.pendingNotifications();
      _errorMessage = null;
    } catch (e) {
      _errorMessage = 'Could not update local reminders: $e';
    } finally {
      _isScheduling = false;
      notifyListeners();
    }
  }

  /// Schedules a short-delay test notification (default 5 seconds) to verify
  /// actual Android notification delivery while respecting privacy mode.
  Future<bool> scheduleTestNotification({
    Duration delay = const Duration(seconds: 5),
  }) async {
    final boundUid = _uid;
    if (_isGuest || boundUid == null || boundUid.isEmpty) {
      _statusMessage = 'Sign in to test personal notifications.';
      notifyListeners();
      return false;
    }
    if (_permissionStatus != NotificationPermissionStatus.granted) {
      final status = await requestPermission();
      if (status != NotificationPermissionStatus.granted) {
        return false;
      }
    }
    final isPrivate = _settings.notificationPrivacy != 'full';
    final id = ReminderTimeUtils.stableId(
      uid: boundUid,
      category: 'test',
      slotKey: 'verification',
    );
    final title = isPrivate ? 'FitPulse Reminder' : 'FitPulse Test Notification';
    final body = isPrivate
        ? 'Private notification check: tap to open FitPulse.'
        : 'Notifications are configured and working on this device.';
    final when = _now().add(delay);
    await _service.scheduleZonedNotification(
      id: id,
      title: title,
      body: body,
      scheduledLocalTime: when,
      channel: NotificationChannels.test,
      payload: AppRoutes.reminders,
    );
    if (kDebugMode && delay <= const Duration(seconds: 15)) {
      Future<void>.delayed(delay, () async {
        if (_uid != boundUid || _isGuest) return;
        await _service.cancelNotification(id);
        await _service.showImmediate(
          id: id,
          title: title,
          body: body,
          channel: NotificationChannels.test,
          payload: AppRoutes.reminders,
        );
      });
    }
    _pending = await _service.pendingNotifications();
    _statusMessage =
        'Test notification scheduled for ${delay.inSeconds} seconds from now.';
    notifyListeners();
    return true;
  }

  Future<void> cancelAll() async {
    await _service.cancelAllNotifications();
    _pending = await _service.pendingNotifications();
    _statusMessage = 'All pending local notifications cancelled.';
    notifyListeners();
  }

  DateTime _nextTimeOfDay(DateTime now, int hour, int minute) {
    var candidate = DateTime(now.year, now.month, now.day, hour, minute);
    if (!candidate.isAfter(now)) {
      candidate = candidate.add(const Duration(days: 1));
    }
    return candidate;
  }

  DateTime _nextWeekdayDate(
    DateTime now,
    int targetWeekday,
    int hour,
    int minute,
  ) {
    var daysUntil = (targetWeekday - now.weekday) % 7;
    var candidate = DateTime(
      now.year,
      now.month,
      now.day + daysUntil,
      hour,
      minute,
    );
    if (!candidate.isAfter(now)) {
      candidate = candidate.add(const Duration(days: 7));
    }
    return candidate;
  }
}

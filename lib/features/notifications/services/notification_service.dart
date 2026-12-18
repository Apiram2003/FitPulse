import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

enum NotificationPermissionStatus {
  notRequested,
  granted,
  denied,
  disabledAtSystem,
}

class PendingNotificationItem {
  const PendingNotificationItem({
    required this.id,
    this.title,
    this.body,
    this.payload,
    this.scheduledAt,
    this.channelId,
  });

  final int id;
  final String? title;
  final String? body;
  final String? payload;
  final DateTime? scheduledAt;
  final String? channelId;
}

class NotificationChannelSpec {
  const NotificationChannelSpec({
    required this.id,
    required this.name,
    required this.description,
  });

  final String id;
  final String name;
  final String description;
}

abstract final class NotificationChannels {
  static const workout = NotificationChannelSpec(
    id: 'fitpulse_workout',
    name: 'Workout Reminders',
    description: 'Scheduled workout and training reminders.',
  );
  static const nutrition = NotificationChannelSpec(
    id: 'fitpulse_nutrition',
    name: 'Meal Reminders',
    description: 'Configurable breakfast, lunch, dinner, and snack reminders.',
  );
  static const hydration = NotificationChannelSpec(
    id: 'fitpulse_hydration',
    name: 'Hydration Reminders',
    description: 'Periodic water intake reminders.',
  );
  static const sleep = NotificationChannelSpec(
    id: 'fitpulse_sleep',
    name: 'Sleep Reminders',
    description: 'Configurable bedtime reminders.',
  );
  static const goals = NotificationChannelSpec(
    id: 'fitpulse_goals',
    name: 'Fitness Goal Reminders',
    description: 'Reminders for active fitness goals.',
  );
  static const summary = NotificationChannelSpec(
    id: 'fitpulse_summary',
    name: 'Daily Summary Reminders',
    description: 'Daily reminder to review FitPulse progress.',
  );
  static const test = NotificationChannelSpec(
    id: 'fitpulse_test',
    name: 'Test Notifications',
    description: 'Verification notifications triggered from Notification Settings.',
  );

  static const List<NotificationChannelSpec> all = [
    workout,
    nutrition,
    hydration,
    sleep,
    goals,
    summary,
    test,
  ];
}

/// Abstract local notification service supporting production Android
/// scheduling and deterministic in-memory testing.
abstract class NotificationService {
  Future<void> initialize({void Function(String? payload)? onNotificationTap});

  Future<NotificationPermissionStatus> checkPermissionStatus();

  Future<NotificationPermissionStatus> requestPermission();

  Future<void> scheduleZonedNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledLocalTime,
    required NotificationChannelSpec channel,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  });

  Future<void> showImmediate({
    required int id,
    required String title,
    required String body,
    required NotificationChannelSpec channel,
    String? payload,
  });

  Future<void> cancelNotification(int id);

  Future<void> cancelAllNotifications();

  Future<List<PendingNotificationItem>> pendingNotifications();

  String get timeZoneName;
}

class FlutterLocalNotificationService implements NotificationService {
  FlutterLocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const _permRequestedKey = 'fitpulse_notif_perm_requested_v1';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  String _timeZoneName = 'UTC';

  @override
  String get timeZoneName => _timeZoneName;

  @override
  Future<void> initialize({
    void Function(String? payload)? onNotificationTap,
  }) async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      _timeZoneName = info.identifier;
      tz.setLocalLocation(tz.getLocation(_timeZoneName));
    } catch (_) {
      _timeZoneName = 'UTC';
      tz.setLocalLocation(tz.UTC);
    }

    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidInit);
      await _plugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (response) {
          onNotificationTap?.call(response.payload);
        },
      );

      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (androidPlugin != null) {
        for (final ch in NotificationChannels.all) {
          await androidPlugin.createNotificationChannel(
            AndroidNotificationChannel(
              ch.id,
              ch.name,
              description: ch.description,
              importance: Importance.defaultImportance,
            ),
          );
        }
      }
      _initialized = true;
    } catch (_) {
      // Platform plugin is unavailable in headless/host widget tests.
    }
  }

  @override
  Future<NotificationPermissionStatus> checkPermissionStatus() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return NotificationPermissionStatus.granted;
    }
    try {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final enabled = await androidPlugin?.areNotificationsEnabled();
      if (enabled == true) {
        return NotificationPermissionStatus.granted;
      }
      final prefs = await SharedPreferences.getInstance();
      final requested = prefs.getBool(_permRequestedKey) ?? false;
      if (!requested) {
        return NotificationPermissionStatus.notRequested;
      }
      return enabled == false
          ? NotificationPermissionStatus.denied
          : NotificationPermissionStatus.disabledAtSystem;
    } catch (_) {
      return NotificationPermissionStatus.notRequested;
    }
  }

  @override
  Future<NotificationPermissionStatus> requestPermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return NotificationPermissionStatus.granted;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_permRequestedKey, true);
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final granted = await androidPlugin?.requestNotificationsPermission();
    if (granted == true) {
      return NotificationPermissionStatus.granted;
    }
    final enabled = await androidPlugin?.areNotificationsEnabled();
    if (enabled == true) {
      return NotificationPermissionStatus.granted;
    }
    return NotificationPermissionStatus.denied;
  }

  @override
  Future<void> scheduleZonedNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledLocalTime,
    required NotificationChannelSpec channel,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    await initialize();
    if (!_initialized) return;
    final location = tz.local;
    final tzDate = tz.TZDateTime.from(scheduledLocalTime, location);
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channel.id,
        channel.name,
        channelDescription: channel.description,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );
    await _plugin.zonedSchedule(
      id: id,
      scheduledDate: tzDate,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: title,
      body: body,
      payload: payload,
      matchDateTimeComponents: matchDateTimeComponents,
    );
  }

  @override
  Future<void> showImmediate({
    required int id,
    required String title,
    required String body,
    required NotificationChannelSpec channel,
    String? payload,
  }) async {
    await initialize();
    if (!_initialized) return;
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channel.id,
        channel.name,
        channelDescription: channel.description,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: details,
      payload: payload,
    );
  }

  @override
  Future<void> cancelNotification(int id) async {
    await initialize();
    if (!_initialized) return;
    await _plugin.cancel(id: id);
  }

  @override
  Future<void> cancelAllNotifications() async {
    await initialize();
    if (!_initialized) return;
    await _plugin.cancelAll();
  }

  @override
  Future<List<PendingNotificationItem>> pendingNotifications() async {
    await initialize();
    if (!_initialized) return const [];
    final pending = await _plugin.pendingNotificationRequests();
    return pending
        .map(
          (p) => PendingNotificationItem(
            id: p.id,
            title: p.title,
            body: p.body,
            payload: p.payload,
          ),
        )
        .toList();
  }
}

/// Deterministic in-memory [NotificationService] for unit & widget tests.
class FakeNotificationService implements NotificationService {
  FakeNotificationService({
    this.permissionStatus = NotificationPermissionStatus.granted,
    this.requestResult = NotificationPermissionStatus.granted,
    String timeZone = 'Asia/Colombo',
  }) : _timeZoneName = timeZone;

  NotificationPermissionStatus permissionStatus;
  NotificationPermissionStatus requestResult;
  final String _timeZoneName;

  bool initialized = false;
  int initializeCalls = 0;
  int cancelAllCalls = 0;
  int requestPermissionCalls = 0;
  void Function(String? payload)? _onTap;
  final Map<int, PendingNotificationItem> scheduled = {};

  @override
  String get timeZoneName => _timeZoneName;

  @override
  Future<void> initialize({
    void Function(String? payload)? onNotificationTap,
  }) async {
    initialized = true;
    initializeCalls++;
    _onTap = onNotificationTap;
  }

  void simulateTap(String? payload) => _onTap?.call(payload);

  @override
  Future<NotificationPermissionStatus> checkPermissionStatus() async =>
      permissionStatus;

  @override
  Future<NotificationPermissionStatus> requestPermission() async {
    requestPermissionCalls++;
    permissionStatus = requestResult;
    return permissionStatus;
  }

  @override
  Future<void> scheduleZonedNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledLocalTime,
    required NotificationChannelSpec channel,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    scheduled[id] = PendingNotificationItem(
      id: id,
      title: title,
      body: body,
      payload: payload,
      scheduledAt: scheduledLocalTime,
      channelId: channel.id,
    );
  }

  @override
  Future<void> showImmediate({
    required int id,
    required String title,
    required String body,
    required NotificationChannelSpec channel,
    String? payload,
  }) async {
    scheduled[id] = PendingNotificationItem(
      id: id,
      title: title,
      body: body,
      payload: payload,
      scheduledAt: DateTime.now(),
      channelId: channel.id,
    );
  }

  @override
  Future<void> cancelNotification(int id) async {
    scheduled.remove(id);
  }

  @override
  Future<void> cancelAllNotifications() async {
    cancelAllCalls++;
    scheduled.clear();
  }

  @override
  Future<List<PendingNotificationItem>> pendingNotifications() async =>
      scheduled.values.toList();
}

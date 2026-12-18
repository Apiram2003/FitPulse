import 'package:cloud_firestore/cloud_firestore.dart';

/// Notification preference flags prepared for M08.3 Local Notifications.
class NotificationPreferencesModel {
  const NotificationPreferencesModel({
    this.enabled = false,
    this.workoutReminders = false,
    this.mealReminders = false,
    this.waterReminders = false,
    this.sleepReminders = false,
    this.goalReminders = false,
    this.dailySummaryReminders = false,
  });

  final bool enabled;
  final bool workoutReminders;
  final bool mealReminders;
  final bool waterReminders;
  final bool sleepReminders;
  final bool goalReminders;
  final bool dailySummaryReminders;

  factory NotificationPreferencesModel.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const NotificationPreferencesModel();
    return NotificationPreferencesModel(
      enabled: map['enabled'] == true,
      workoutReminders: map['workoutReminders'] == true,
      mealReminders: map['mealReminders'] == true,
      waterReminders: map['waterReminders'] == true,
      sleepReminders: map['sleepReminders'] == true,
      goalReminders: map['goalReminders'] == true,
      dailySummaryReminders: map['dailySummaryReminders'] == true,
    );
  }

  Map<String, dynamic> toMap() => {
    'enabled': enabled,
    'workoutReminders': workoutReminders,
    'mealReminders': mealReminders,
    'waterReminders': waterReminders,
    'sleepReminders': sleepReminders,
    'goalReminders': goalReminders,
    'dailySummaryReminders': dailySummaryReminders,
  };

  NotificationPreferencesModel copyWith({
    bool? enabled,
    bool? workoutReminders,
    bool? mealReminders,
    bool? waterReminders,
    bool? sleepReminders,
    bool? goalReminders,
    bool? dailySummaryReminders,
  }) {
    return NotificationPreferencesModel(
      enabled: enabled ?? this.enabled,
      workoutReminders: workoutReminders ?? this.workoutReminders,
      mealReminders: mealReminders ?? this.mealReminders,
      waterReminders: waterReminders ?? this.waterReminders,
      sleepReminders: sleepReminders ?? this.sleepReminders,
      goalReminders: goalReminders ?? this.goalReminders,
      dailySummaryReminders:
          dailySummaryReminders ?? this.dailySummaryReminders,
    );
  }
}

/// Quiet hours settings (`HH:mm`).
class QuietHoursModel {
  const QuietHoursModel({
    this.enabled = false,
    this.startTime = '22:00',
    this.endTime = '07:00',
  });

  final bool enabled;
  final String startTime;
  final String endTime;

  factory QuietHoursModel.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const QuietHoursModel();
    return QuietHoursModel(
      enabled: map['enabled'] == true,
      startTime: (map['startTime'] as String?) ?? '22:00',
      endTime: (map['endTime'] as String?) ?? '07:00',
    );
  }

  Map<String, dynamic> toMap() => {
    'enabled': enabled,
    'startTime': startTime,
    'endTime': endTime,
  };

  QuietHoursModel copyWith({
    bool? enabled,
    String? startTime,
    String? endTime,
  }) {
    return QuietHoursModel(
      enabled: enabled ?? this.enabled,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
    );
  }
}

/// Strongly typed model aligned with `users/{uid}/settings/preferences`.
class AppSettings {
  const AppSettings({
    this.themeMode = 'light',
    this.languageCode = 'en',
    this.measurementSystem = 'metric',
    this.dateFormat = 'yyyy-MM-dd',
    this.timeFormat = '24h',
    this.firstDayOfWeek = 'monday',
    this.defaultAnalyticsPeriod = '7d',
    this.notificationPreferences = const NotificationPreferencesModel(),
    this.quietHours = const QuietHoursModel(),
    this.notificationPrivacy = 'private',
    this.updatedAt,
    this.hasPendingWrites = false,
    this.isFromCache = false,
  });

  static const List<String> allowedThemeModes = ['light', 'dark'];
  static const List<String> allowedDateFormats = ['yyyy-MM-dd', 'dd/MM/yyyy'];
  static const List<String> allowedTimeFormats = ['12h', '24h'];
  static const List<String> allowedFirstDays = ['monday', 'sunday'];
  static const List<String> allowedAnalyticsPeriods = ['7d', '30d', '90d'];
  static const List<String> allowedNotificationPrivacy = ['full', 'private'];

  final String themeMode;
  final String languageCode;
  final String measurementSystem;
  final String dateFormat;
  final String timeFormat;
  final String firstDayOfWeek;
  final String defaultAnalyticsPeriod;
  final NotificationPreferencesModel notificationPreferences;
  final QuietHoursModel quietHours;
  final String notificationPrivacy;
  final DateTime? updatedAt;
  final bool hasPendingWrites;
  final bool isFromCache;

  factory AppSettings.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return AppSettings(
      themeMode: allowedThemeModes.contains(data['themeMode'])
          ? data['themeMode'] as String
          : 'light',
      languageCode: 'en',
      measurementSystem: 'metric',
      dateFormat: allowedDateFormats.contains(data['dateFormat'])
          ? data['dateFormat'] as String
          : 'yyyy-MM-dd',
      timeFormat: allowedTimeFormats.contains(data['timeFormat'])
          ? data['timeFormat'] as String
          : '24h',
      firstDayOfWeek: allowedFirstDays.contains(data['firstDayOfWeek'])
          ? data['firstDayOfWeek'] as String
          : 'monday',
      defaultAnalyticsPeriod:
          allowedAnalyticsPeriods.contains(data['defaultAnalyticsPeriod'])
          ? data['defaultAnalyticsPeriod'] as String
          : '7d',
      notificationPreferences: NotificationPreferencesModel.fromMap(
        data['notificationPreferences'] as Map<String, dynamic>?,
      ),
      quietHours: QuietHoursModel.fromMap(
        data['quietHours'] as Map<String, dynamic>?,
      ),
      notificationPrivacy:
          allowedNotificationPrivacy.contains(data['notificationPrivacy'])
          ? data['notificationPrivacy'] as String
          : 'private',
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate().toLocal(),
      hasPendingWrites: doc.metadata.hasPendingWrites,
      isFromCache: doc.metadata.isFromCache,
    );
  }

  Map<String, dynamic> toFirestoreMap() => {
    'themeMode': allowedThemeModes.contains(themeMode) ? themeMode : 'light',
    'languageCode': 'en',
    'measurementSystem': 'metric',
    'dateFormat': allowedDateFormats.contains(dateFormat)
        ? dateFormat
        : 'yyyy-MM-dd',
    'timeFormat': allowedTimeFormats.contains(timeFormat) ? timeFormat : '24h',
    'firstDayOfWeek': allowedFirstDays.contains(firstDayOfWeek)
        ? firstDayOfWeek
        : 'monday',
    'defaultAnalyticsPeriod':
        allowedAnalyticsPeriods.contains(defaultAnalyticsPeriod)
        ? defaultAnalyticsPeriod
        : '7d',
    'notificationPreferences': notificationPreferences.toMap(),
    'quietHours': quietHours.toMap(),
    'notificationPrivacy':
        allowedNotificationPrivacy.contains(notificationPrivacy)
        ? notificationPrivacy
        : 'full',
    'updatedAt': FieldValue.serverTimestamp(),
  };

  AppSettings copyWith({
    String? themeMode,
    String? dateFormat,
    String? timeFormat,
    String? firstDayOfWeek,
    String? defaultAnalyticsPeriod,
    NotificationPreferencesModel? notificationPreferences,
    QuietHoursModel? quietHours,
    String? notificationPrivacy,
    DateTime? updatedAt,
    bool? hasPendingWrites,
    bool? isFromCache,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      languageCode: 'en',
      measurementSystem: 'metric',
      dateFormat: dateFormat ?? this.dateFormat,
      timeFormat: timeFormat ?? this.timeFormat,
      firstDayOfWeek: firstDayOfWeek ?? this.firstDayOfWeek,
      defaultAnalyticsPeriod:
          defaultAnalyticsPeriod ?? this.defaultAnalyticsPeriod,
      notificationPreferences:
          notificationPreferences ?? this.notificationPreferences,
      quietHours: quietHours ?? this.quietHours,
      notificationPrivacy: notificationPrivacy ?? this.notificationPrivacy,
      updatedAt: updatedAt ?? this.updatedAt,
      hasPendingWrites: hasPendingWrites ?? this.hasPendingWrites,
      isFromCache: isFromCache ?? this.isFromCache,
    );
  }
}

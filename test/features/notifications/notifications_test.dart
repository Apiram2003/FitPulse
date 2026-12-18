import 'package:fitpulse/core/routes/app_routes.dart';
import 'package:fitpulse/core/routes/route_guard.dart';
import 'package:fitpulse/core/theme/app_theme.dart';
import 'package:fitpulse/features/goals/models/fitness_goal.dart';
import 'package:fitpulse/features/notifications/models/notification_schedule_config.dart';
import 'package:fitpulse/features/notifications/services/notification_service.dart';
import 'package:fitpulse/features/notifications/viewmodels/notifications_viewmodel.dart';
import 'package:fitpulse/features/notifications/views/notification_settings_screen.dart';
import 'package:fitpulse/features/profile/models/user_profile.dart';
import 'package:fitpulse/features/settings/models/app_settings.dart';
import 'package:fitpulse/features/settings/repositories/settings_repository.dart';
import 'package:fitpulse/features/settings/viewmodels/settings_viewmodel.dart';
import 'package:fitpulse/features/workout/models/workout_plan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSettingsRepository implements SettingsRepository {
  final Map<String, AppSettings> _store = {};

  @override
  Future<AppSettings> loadLocalPreferences() async => const AppSettings();

  @override
  Future<void> saveLocalPreferences(AppSettings settings) async {}

  @override
  Future<void> saveUserSettings(String uid, AppSettings settings) async {
    _store[uid] = settings;
  }

  @override
  Stream<AppSettings?> watchUserSettings(String uid) =>
      Stream.value(_store[uid]);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('NotificationScheduleConfig & ReminderTimeUtils', () {
    test('serializes and validates reminder times with safe fallbacks', () {
      const cfg = NotificationScheduleConfig(
        workoutLeadMinutes: 15,
        breakfastTime: '07:30',
        waterIntervalHours: 3,
        snackEnabled: true,
      );
      final restored = NotificationScheduleConfig.fromJsonString(
        cfg.toJsonString(),
      );
      expect(restored.workoutLeadMinutes, 15);
      expect(restored.breakfastTime, '07:30');
      expect(restored.waterIntervalHours, 3);
      expect(restored.snackEnabled, isTrue);

      final invalid = NotificationScheduleConfig.fromMap({
        'workoutLeadMinutes': 999,
        'breakfastTime': '99:99',
        'waterIntervalHours': 12,
      });
      expect(invalid.workoutLeadMinutes, 30);
      expect(invalid.breakfastTime, '08:00');
      expect(invalid.waterIntervalHours, 2);
    });

    test('generates deterministic positive 31-bit notification IDs', () {
      final a1 = ReminderTimeUtils.stableId(
        uid: 'user_a',
        category: 'workout',
        slotKey: 'plan_1',
      );
      final a2 = ReminderTimeUtils.stableId(
        uid: 'user_a',
        category: 'workout',
        slotKey: 'plan_1',
      );
      final b1 = ReminderTimeUtils.stableId(
        uid: 'user_b',
        category: 'workout',
        slotKey: 'plan_1',
      );
      expect(a1, a2);
      expect(a1, isPositive);
      expect(a1, isNot(equals(b1)));
    });

    test('evaluates same-day and overnight quiet hours accurately', () {
      const overnight = QuietHoursModel(
        enabled: true,
        startTime: '22:00',
        endTime: '07:00',
      );
      expect(ReminderTimeUtils.isTimeInQuietHours('22:00', overnight), isTrue);
      expect(ReminderTimeUtils.isTimeInQuietHours('23:30', overnight), isTrue);
      expect(ReminderTimeUtils.isTimeInQuietHours('03:15', overnight), isTrue);
      expect(ReminderTimeUtils.isTimeInQuietHours('06:59', overnight), isTrue);
      expect(ReminderTimeUtils.isTimeInQuietHours('07:00', overnight), isFalse);
      expect(ReminderTimeUtils.isTimeInQuietHours('14:00', overnight), isFalse);

      const sameDay = QuietHoursModel(
        enabled: true,
        startTime: '13:00',
        endTime: '15:00',
      );
      expect(ReminderTimeUtils.isTimeInQuietHours('13:30', sameDay), isTrue);
      expect(ReminderTimeUtils.isTimeInQuietHours('15:00', sameDay), isFalse);
    });

    test('computes water slots skipping quiet hours', () {
      const cfg = NotificationScheduleConfig(
        waterIntervalHours: 2,
        waterStartTime: '06:00',
        waterEndTime: '22:00',
      );
      const quiet = QuietHoursModel(
        enabled: true,
        startTime: '22:00',
        endTime: '07:00',
      );
      final slots = ReminderTimeUtils.computeWaterReminderMinutes(
        config: cfg,
        quietHours: quiet,
      );
      // 06:00 and 22:00 are skipped; 08:00..20:00 remain (7 slots).
      expect(slots.first, 8 * 60);
      expect(slots.last, 20 * 60);
      expect(slots.length, 7);
    });
  });

  group('NotificationsViewModel lifecycle, privacy & isolation', () {
    test('schedules eligible reminders, prevents duplicates, and cancels on disable', () async {
      final service = FakeNotificationService();
      final vm = NotificationsViewModel(
        service: service,
        nowProvider: () => DateTime(2026, 12, 18, 6, 0),
      );
      final settings = const AppSettings(
        notificationPreferences: NotificationPreferencesModel(
          enabled: true,
          workoutReminders: true,
          mealReminders: true,
          waterReminders: true,
          sleepReminders: true,
          goalReminders: true,
          dailySummaryReminders: true,
        ),
        notificationPrivacy: 'private',
      );
      final plans = [
        WorkoutPlan(
          planId: 'p1',
          workoutName: 'Push Day',
          scheduledDate: '2026-12-18',
          location: 'gym',
          difficulty: 'intermediate',
          estimatedDurationMinutes: 45,
          exercises: const [],
          status: 'scheduled',
        ),
        WorkoutPlan(
          planId: 'p2',
          workoutName: 'Old Done',
          scheduledDate: '2026-12-18',
          location: 'home',
          difficulty: 'beginner',
          estimatedDurationMinutes: 30,
          exercises: const [],
          status: 'completed',
        ),
      ];
      final goals = [
        const FitnessGoal(
          goalId: 'g1',
          goalName: 'Daily Steps',
          category: GoalCategory.workout,
          metricType: GoalMetricType.workoutDurationMinutes,
          comparisonType: GoalComparisonType.minimum,
          targetValue: 30,
          unit: 'minutes',
          frequency: GoalFrequency.daily,
          startDate: '2026-12-01',
          status: GoalStatus.active,
          reminderEnabled: true,
        ),
      ];

      await vm.bindSession(
        isGuest: false,
        uid: 'uid_a',
        settings: settings,
        profile: UserProfile(
          uid: 'uid_a',
          fullName: 'Test User',
          email: 't@example.com',
          dateOfBirth: '2000-01-01',
          heightCm: 175,
          fitnessObjective: 'general_fitness',
          experienceLevel: 'beginner',
          activityLevel: 'moderate',
          workoutLocation: 'home',
          preferredWorkoutDays: const ['fri'],
          preferredWorkoutTime: '18:00',
          profileCompleted: true,
          termsVersion: '1.0',
        ),
        workoutPlans: plans,
        goals: goals,
      );

      final countFirst = vm.pending.length;
      expect(countFirst, greaterThan(5));
      // Private content must not leak workout plan name or sensitive data.
      expect(
        vm.pending.every((n) => !(n.body?.contains('Push Day') ?? false)),
        isTrue,
      );

      // Rescheduling again must not create duplicates.
      await vm.rescheduleAll();
      expect(vm.pending.length, countFirst);

      // Master disable cancels all pending reminders.
      await vm.updateDependencies(
        settings: settings.copyWith(
          notificationPreferences: settings.notificationPreferences.copyWith(
            enabled: false,
          ),
        ),
      );
      expect(vm.pending, isEmpty);
    });

    test('clears reminders on account switch and blocks Guest Mode scheduling', () async {
      final service = FakeNotificationService();
      final vm = NotificationsViewModel(
        service: service,
        nowProvider: () => DateTime(2026, 12, 18, 6, 0),
      );
      final settings = const AppSettings(
        notificationPreferences: NotificationPreferencesModel(
          enabled: true,
          sleepReminders: true,
        ),
      );
      await vm.bindSession(isGuest: false, uid: 'uid_a', settings: settings);
      expect(vm.pending.length, 1);

      await vm.bindSession(isGuest: true, uid: null, settings: settings);
      expect(vm.pending, isEmpty);
      expect(await vm.scheduleTestNotification(), isFalse);
    });

    test('respects denied notification permission without scheduling', () async {
      final service = FakeNotificationService(
        permissionStatus: NotificationPermissionStatus.denied,
        requestResult: NotificationPermissionStatus.denied,
      );
      final vm = NotificationsViewModel(
        service: service,
        nowProvider: () => DateTime(2026, 12, 18, 6, 0),
      );
      await vm.bindSession(
        isGuest: false,
        uid: 'uid_a',
        settings: const AppSettings(
          notificationPreferences: NotificationPreferencesModel(
            enabled: true,
            sleepReminders: true,
          ),
        ),
      );
      expect(vm.pending, isEmpty);
      expect(vm.permissionStatus, NotificationPermissionStatus.denied);
    });

    test('RouteGuard restricts reminders and reports for Guest users', () {
      expect(RouteGuard.allows(AppRoutes.reminders, AccessState.guest), isFalse);
      expect(RouteGuard.allows(AppRoutes.reports, AccessState.guest), isFalse);
      expect(
        RouteGuard.allows(AppRoutes.reminders, AccessState.eligible),
        isTrue,
      );
      expect(
        RouteGuard.allows(AppRoutes.reports, AccessState.eligible),
        isTrue,
      );
    });
  });

  testWidgets('NotificationSettingsScreen renders sections and controls', (
    tester,
  ) async {
    final settingsVm = SettingsViewModel(
      settingsRepository: _FakeSettingsRepository(),
    );
    await settingsVm.bindSession(isGuest: false, uid: 'uid_a');
    final notifVm = NotificationsViewModel(service: FakeNotificationService());
    await notifVm.bindSession(isGuest: false, uid: 'uid_a');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settingsVm),
          ChangeNotifierProvider.value(value: notifVm),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const NotificationSettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Enable Reminders'), findsOneWidget);
    expect(find.text('Workout Reminders'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Meal Reminders'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Meal Reminders'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Water Reminders'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Water Reminders'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Sleep Reminders'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Sleep Reminders'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Send Test Notification (5s)'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Send Test Notification (5s)'), findsOneWidget);
  });
}

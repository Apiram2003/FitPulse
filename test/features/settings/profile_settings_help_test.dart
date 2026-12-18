import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:fitpulse/core/theme/app_theme.dart';
import 'package:fitpulse/features/analytics/models/analytics_models.dart';
import 'package:fitpulse/features/profile/views/my_profile_screen.dart';
import 'package:fitpulse/features/settings/models/app_settings.dart';
import 'package:fitpulse/features/settings/repositories/settings_repository.dart';
import 'package:fitpulse/features/settings/repositories/theme_preferences_repository.dart';
import 'package:fitpulse/features/settings/viewmodels/settings_viewmodel.dart';
import 'package:fitpulse/features/settings/viewmodels/theme_viewmodel.dart';
import 'package:fitpulse/features/settings/views/about_screen.dart';
import 'package:fitpulse/features/settings/views/application_settings_screen.dart';
import 'package:fitpulse/features/settings/views/help_centre_screen.dart';

class _FakeSettingsRepository implements SettingsRepository {
  final Map<String, StreamController<AppSettings?>> _streams = {};
  final Map<String, AppSettings> savedRemote = {};
  AppSettings local = const AppSettings();

  StreamController<AppSettings?> _ctrl(String uid) =>
      _streams.putIfAbsent(uid, () => StreamController.broadcast(sync: true));

  void emitRemote(String uid, AppSettings? s) => _ctrl(uid).add(s);

  @override
  Stream<AppSettings?> watchUserSettings(String uid) => _ctrl(uid).stream;

  @override
  Future<void> saveUserSettings(String uid, AppSettings settings) async {
    savedRemote[uid] = settings;
    emitRemote(uid, settings);
  }

  @override
  Future<AppSettings> loadLocalPreferences() async => local;

  @override
  Future<void> saveLocalPreferences(AppSettings settings) async {
    local = settings;
  }
}

void main() {
  group('AppSettings & SettingsViewModel', () {
    test('serializes approved settings fields cleanly', () {
      const s = AppSettings(
        themeMode: 'dark',
        dateFormat: 'dd/MM/yyyy',
        timeFormat: '12h',
        firstDayOfWeek: 'sunday',
        defaultAnalyticsPeriod: '30d',
        notificationPreferences: NotificationPreferencesModel(
          enabled: true,
          waterReminders: true,
        ),
        quietHours: QuietHoursModel(
          enabled: true,
          startTime: '22:00',
          endTime: '06:30',
        ),
        notificationPrivacy: 'private',
      );
      final map = s.toFirestoreMap();
      expect(map['themeMode'], 'dark');
      expect(map['languageCode'], 'en');
      expect(map['measurementSystem'], 'metric');
      expect(map['dateFormat'], 'dd/MM/yyyy');
      expect(map['timeFormat'], '12h');
      expect(map['firstDayOfWeek'], 'sunday');
      expect(map['defaultAnalyticsPeriod'], '30d');
      expect(map['notificationPrivacy'], 'private');
    });

    test('formats dates/times, isolates users, and blocks guest Firestore writes', () async {
      final repo = _FakeSettingsRepository();
      final vm = SettingsViewModel(settingsRepository: repo);

      await vm.bindSession(isGuest: false, uid: 'uid_a');
      await vm.updateSettings(
        const AppSettings(
          dateFormat: 'dd/MM/yyyy',
          timeFormat: '12h',
          defaultAnalyticsPeriod: '90d',
        ),
      );
      expect(vm.formatIsoDate('2026-12-18'), '18/12/2026');
      expect(vm.formatTime(DateTime(2026, 12, 18, 18, 30)), '6:30 PM');
      expect(vm.defaultAnalyticsPeriodEnum, AnalyticsPeriod.days90);
      expect(repo.savedRemote.containsKey('uid_a'), isTrue);

      await vm.bindSession(isGuest: false, uid: 'uid_b');
      repo.emitRemote('uid_b', const AppSettings());
      repo.emitRemote(
        'uid_a',
        const AppSettings(dateFormat: 'dd/MM/yyyy', timeFormat: '12h'),
      );
      expect(vm.settings.dateFormat, 'yyyy-MM-dd');

      await vm.bindSession(isGuest: true, uid: null);
      await vm.updateSettings(const AppSettings(timeFormat: '12h'));
      expect(repo.savedRemote.containsKey('null'), isFalse);
      vm.dispose();
    });

    test('MyProfileScreen calculates age and initials accurately', () {
      expect(
        MyProfileScreen.calculateAge(
          '2000-12-19',
          now: DateTime(2026, 12, 18),
        ),
        25,
      );
      expect(
        MyProfileScreen.calculateAge(
          '2000-12-18',
          now: DateTime(2026, 12, 18),
        ),
        26,
      );
      expect(MyProfileScreen.initials('Jordan Lee'), 'JL');
    });
  });

  group('Settings, Help Centre & About UI', () {
    testWidgets('ApplicationSettingsScreen renders at 320x640 2.0x Dark', (
      tester,
    ) async {
      final repo = _FakeSettingsRepository();
      final vm = SettingsViewModel(settingsRepository: repo);
      final themeVm = ThemeViewModel(ThemePreferencesRepository());
      await vm.bindSession(isGuest: true, uid: null);

      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: vm),
            ChangeNotifierProvider.value(value: themeVm),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
              child: const ApplicationSettingsScreen(),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Application Settings'), findsOneWidget);
      expect(tester.takeException(), isNull);
      vm.dispose();
    });

    testWidgets('HelpCentreScreen searches FAQs and shows no-results state', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const HelpCentreScreen()),
      );
      expect(find.text('Help Centre'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'BMI');
      await tester.pump();
      expect(find.text('Is BMI a medical diagnosis?'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'zzzzzz_nonexistent');
      await tester.pump();
      expect(find.text('No matching FAQs'), findsOneWidget);
    });

    testWidgets('AboutScreen displays verified developer and legal info', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const AboutScreen()),
      );
      expect(find.text('FitPulse'), findsWidgets);
      expect(find.textContaining('1.0.0+1'), findsWidgets);
      expect(find.textContaining('R. Apiram'), findsWidgets);
      expect(find.textContaining('apiram0905@gmail.com'), findsWidgets);
    });
  });
}

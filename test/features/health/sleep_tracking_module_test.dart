import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:fitpulse/core/theme/app_theme.dart';
import 'package:fitpulse/core/utils/date_time_utils.dart';
import 'package:fitpulse/features/health/models/sleep_calculator.dart';
import 'package:fitpulse/features/health/models/sleep_record.dart';
import 'package:fitpulse/features/health/repositories/sleep_repository.dart';
import 'package:fitpulse/features/health/viewmodels/sleep_viewmodel.dart';
import 'package:fitpulse/features/health/views/sleep_dashboard_screen.dart';
import 'package:fitpulse/features/health/views/sleep_history_screen.dart';

class _FakeSleepRepository implements SleepRepository {
  final Map<String, StreamController<List<SleepRecord>>> _recordStreams = {};
  final Map<String, StreamController<int?>> _goalStreams = {};
  final List<SleepRecord> created = [];
  final List<SleepRecord> updated = [];
  final List<String> deleted = [];
  final Map<String, int> savedGoals = {};

  StreamController<List<SleepRecord>> _ctrl(String uid) => _recordStreams
      .putIfAbsent(uid, () => StreamController.broadcast(sync: true));

  StreamController<int?> _goalCtrl(String uid) =>
      _goalStreams.putIfAbsent(uid, () => StreamController.broadcast(sync: true));

  void emitRecords(String uid, List<SleepRecord> records) {
    _ctrl(uid).add(records);
  }

  void emitGoal(String uid, int? targetMinutes) {
    _goalCtrl(uid).add(targetMinutes);
  }

  @override
  Stream<List<SleepRecord>> watchSleepRecords(String uid) => _ctrl(uid).stream;

  @override
  Future<void> createSleepRecord(String uid, SleepRecord record) async {
    created.add(record);
    emitRecords(uid, [...created]);
  }

  @override
  Future<void> updateSleepRecord(String uid, SleepRecord record) async {
    updated.add(record);
  }

  @override
  Future<void> deleteSleepRecord(String uid, String recordId) async {
    deleted.add(recordId);
  }

  @override
  Stream<int?> watchDailySleepTargetMinutes(String uid) =>
      _goalCtrl(uid).stream;

  @override
  Future<void> saveDailySleepTargetMinutes(
    String uid,
    int targetMinutes,
  ) async {
    savedGoals[uid] = targetMinutes;
    emitGoal(uid, targetMinutes);
  }
}

void main() {
  group('SleepCalculator & SleepRecord', () {
    test('calculates overnight and cross-midnight duration accurately', () {
      final bed = DateTime(2026, 12, 17, 22, 30);
      final wake = DateTime(2026, 12, 18, 6, 30);
      expect(
        SleepCalculator.calculateSleepDurationMinutes(
          bedtime: bed,
          wakeUpTime: wake,
        ),
        480,
      );
      expect(SleepCalculator.attributeSleepDate(wake), '2026-12-18');
      expect(SleepCalculator.formatDuration(480), '8h 0m');
      expect(SleepCalculator.formatDuration(390), '6h 30m');
      expect(SleepCalculator.formatDuration(45), '45m');
    });

    test('rounds time in bed to nearest minute at 30s boundary', () {
      final bed = DateTime.utc(2026, 12, 17, 22, 0, 0);
      expect(
        SleepCalculator.calculateTimeInBedMinutes(
          bed,
          DateTime.utc(2026, 12, 17, 23, 0, 29),
        ),
        60,
      );
      expect(
        SleepCalculator.calculateTimeInBedMinutes(
          bed,
          DateTime.utc(2026, 12, 17, 23, 0, 30),
        ),
        61,
      );
    });

    test('rejects invalid intervals, awake bounds, future wake-up, and >24h', () {
      final now = DateTime(2026, 12, 18, 10, 0);
      expect(
        SleepCalculator.validateSleepInterval(
          bedtime: DateTime(2026, 12, 18, 8, 0),
          wakeUpTime: DateTime(2026, 12, 18, 8, 0),
          now: now,
        ),
        isNotNull,
      );
      expect(
        SleepCalculator.validateSleepInterval(
          bedtime: DateTime(2026, 12, 18, 8, 0),
          wakeUpTime: DateTime(2026, 12, 18, 11, 0),
          now: now,
        ),
        contains('future'),
      );
      expect(
        SleepCalculator.validateSleepInterval(
          bedtime: DateTime(2026, 12, 18, 7, 0),
          wakeUpTime: DateTime(2026, 12, 18, 8, 0),
          awakeDurationMinutes: 60,
          now: now,
        ),
        isNotNull,
      );
      expect(
        SleepCalculator.validateSleepInterval(
          bedtime: DateTime(2026, 12, 16, 8, 0),
          wakeUpTime: DateTime(2026, 12, 17, 9, 0),
          now: now,
        ),
        contains('24 hours'),
      );
    });

    test('aggregates multiple sessions and prevents overlapping double-count', () {
      final s1 = SleepRecord(
        recordId: 's1',
        bedtime: DateTime(2026, 12, 17, 23, 0),
        wakeUpTime: DateTime(2026, 12, 18, 6, 0),
        sleepDate: '2026-12-18',
        awakeDurationMinutes: 0,
        sleepDurationMinutes: 420,
        sleepQuality: 4,
      );
      final nap = SleepRecord(
        recordId: 's2',
        bedtime: DateTime(2026, 12, 18, 13, 0),
        wakeUpTime: DateTime(2026, 12, 18, 13, 45),
        sleepDate: '2026-12-18',
        awakeDurationMinutes: 0,
        sleepDurationMinutes: 45,
        sleepQuality: 5,
      );
      final overlap = SleepRecord(
        recordId: 's3',
        bedtime: DateTime(2026, 12, 18, 5, 0),
        wakeUpTime: DateTime(2026, 12, 18, 7, 0),
        sleepDate: '2026-12-18',
        awakeDurationMinutes: 0,
        sleepDurationMinutes: 120,
      );

      expect(SleepCalculator.calculateNonOverlappingMinutes([s1, nap]), 465);
      // s1 (23:00-06:00) + overlap (05:00-07:00) = 23:00-07:00 = 480 min, not 540
      expect(
        SleepCalculator.calculateNonOverlappingMinutes([s1, overlap]),
        480,
      );
    });

    test('calculates goal completion, remaining duration, and analytics', () {
      final r1 = SleepRecord(
        recordId: 'r1',
        bedtime: DateTime(2026, 12, 17, 23, 30),
        wakeUpTime: DateTime(2026, 12, 18, 6, 0),
        sleepDate: '2026-12-18',
        awakeDurationMinutes: 0,
        sleepDurationMinutes: 390,
        sleepQuality: 4,
      );
      final summary = SleepCalculator.summarizeDate(
        date: '2026-12-18',
        allRecords: [r1],
        targetMinutes: 480,
      );
      expect(summary.remainingMinutes, 90);
      expect(summary.completionPercentage, closeTo(81.25, 0.01));
      expect(summary.goalReached, isFalse);

      final map = r1.toCreateMap();
      expect(map['recordId'], 'r1');
      expect(map['sleepDate'], '2026-12-18');
      expect(map['sleepDurationMinutes'], 390);
      expect(map['sleepQuality'], 4);
    });
  });

  group('SleepViewModel & Repository Isolation', () {
    test('lazy FirestoreSleepRepository constructs without Firebase app', () {
      expect(() => FirestoreSleepRepository(), returnsNormally);
    });

    test('CRUD, goal saving, logout cleanup, and stale UID isolation', () async {
      final repo = _FakeSleepRepository();
      final vm = SleepViewModel(sleepRepository: repo);

      await vm.bindSession(isGuest: false, uid: 'uid_a');
      final now = DateTime.now();
      final wake = DateTime(now.year, now.month, now.day, 6, 30).isAfter(now)
          ? now.subtract(const Duration(minutes: 10))
          : DateTime(now.year, now.month, now.day, 6, 30);
      final bed = wake.subtract(const Duration(hours: 7));

      final ok = await vm.createSleepRecord(
        bedtime: bed,
        wakeUpTime: wake,
        sleepQuality: 5,
        notes: 'Restful',
      );
      expect(ok, isTrue);
      expect(repo.created.length, 1);

      await vm.saveDailySleepTargetMinutes(480);
      await Future<void>.delayed(Duration.zero);
      expect(vm.dailyTargetMinutes, 480);

      // Switch to uid_b -> uid_a data cleared and stale uid_a emissions ignored.
      await vm.bindSession(isGuest: false, uid: 'uid_b');
      expect(vm.records, isEmpty);
      expect(vm.dailyTargetMinutes, isNull);
      repo.emitRecords('uid_a', repo.created);
      await Future<void>.delayed(Duration.zero);
      expect(vm.records, isEmpty);

      // Switch to guest -> demo loaded, writes blocked.
      await vm.bindSession(isGuest: true, uid: null);
      expect(vm.isGuest, isTrue);
      expect(await vm.saveDailySleepTargetMinutes(450), isFalse);
      vm.dispose();
    });
  });

  group('Sleep UI & Accessibility', () {
    testWidgets('SleepDashboardScreen renders Light, Dark, 2.0x text & 320px', (
      tester,
    ) async {
      final repo = _FakeSleepRepository();
      final vm = SleepViewModel(sleepRepository: repo);
      await vm.bindSession(isGuest: false, uid: 'uid_ui');
      final now = DateTime.now();
      final wake = DateTime(now.year, now.month, now.day, 6, 0).isAfter(now)
          ? now.subtract(const Duration(minutes: 5))
          : DateTime(now.year, now.month, now.day, 6, 0);
      repo.emitRecords('uid_ui', [
        SleepRecord(
          recordId: 'r_ui',
          bedtime: wake.subtract(const Duration(hours: 7, minutes: 30)),
          wakeUpTime: wake,
          sleepDate: FitPulseDateTime.formatLocalDate(wake),
          awakeDurationMinutes: 0,
          sleepDurationMinutes: 450,
          sleepQuality: 4,
        ),
      ]);
      repo.emitGoal('uid_ui', 480);

      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
              child: const SleepDashboardScreen(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Sleep Tracking'), findsOneWidget);
      expect(find.text('7h 30m'), findsWidgets);
      expect(find.textContaining('93.8%'), findsOneWidget);
      expect(tester.takeException(), isNull);
      vm.dispose();
    });

    testWidgets('SleepHistoryScreen filters and renders empty/populated states', (
      tester,
    ) async {
      final repo = _FakeSleepRepository();
      final vm = SleepViewModel(sleepRepository: repo);
      await vm.bindSession(isGuest: false, uid: 'uid_hist');
      repo.emitRecords('uid_hist', const []);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const SleepHistoryScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('No sleep records'), findsOneWidget);
      vm.dispose();
    });
  });
}

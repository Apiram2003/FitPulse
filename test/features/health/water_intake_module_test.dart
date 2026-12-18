import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitpulse/core/routes/app_routes.dart';
import 'package:fitpulse/core/routes/route_guard.dart';
import 'package:fitpulse/core/theme/app_theme.dart';
import 'package:fitpulse/features/guest/models/guest_demo_data.dart';
import 'package:fitpulse/features/guest/repositories/guest_demo_repository.dart';
import 'package:fitpulse/features/health/models/hydration_calculator.dart';
import 'package:fitpulse/features/health/models/water_record.dart';
import 'package:fitpulse/features/health/repositories/water_repository.dart';
import 'package:fitpulse/features/health/viewmodels/water_viewmodel.dart';
import 'package:fitpulse/features/health/views/water_dashboard_screen.dart';
import 'package:fitpulse/features/health/views/water_history_screen.dart';
import 'package:fitpulse/features/health/widgets/water_intake_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeGuestDemoRepository implements GuestDemoRepository {
  @override
  Future<GuestDemoData> getDemoData() async => const GuestDemoData(
    isDemoData: true,
    label: 'Sample Guest Data (Fictional)',
    disclaimer: 'Fictional preview only.',
    summary: GuestDemoSummary(
      sampleUserName: 'Guest Preview',
      weeklyWorkoutsCompleted: 3,
      weeklyWorkoutTarget: 4,
      dailyCaloriesKcal: 1840,
      dailyCalorieTargetKcal: 2100,
      dailyWaterMl: 1750,
      dailyWaterTargetMl: 2500,
      lastSleepMinutes: 450,
      sleepTargetMinutes: 480,
      latestWeightKg: 71.4,
      sampleHeightCm: 174,
    ),
  );
}

class _FakeWaterRepository implements WaterRepository {
  final Map<String, List<WaterRecord>> _records = {};
  final Map<String, int?> _targets = {};
  final _recCtrl = StreamController<List<WaterRecord>>.broadcast();
  final _tgtCtrl = StreamController<int?>.broadcast();

  @override
  Stream<List<WaterRecord>> watchWaterRecords(String uid) => Stream.multi((c) {
    c.add(List.unmodifiable(_records[uid] ?? const []));
    final sub = _recCtrl.stream.listen(
      (_) => c.add(List.unmodifiable(_records[uid] ?? const [])),
    );
    c.onCancel = sub.cancel;
  });

  @override
  Future<void> createWaterRecord(String uid, WaterRecord record) async {
    final list = _records.putIfAbsent(uid, () => []);
    list.add(record);
    _recCtrl.add(list);
  }

  @override
  Future<void> updateWaterRecord(String uid, WaterRecord record) async {
    final list = _records.putIfAbsent(uid, () => []);
    final idx = list.indexWhere((r) => r.recordId == record.recordId);
    if (idx >= 0) list[idx] = record;
    _recCtrl.add(list);
  }

  @override
  Future<void> deleteWaterRecord(String uid, String recordId) async {
    final list = _records.putIfAbsent(uid, () => []);
    list.removeWhere((r) => r.recordId == recordId);
    _recCtrl.add(list);
  }

  @override
  Stream<int?> watchDailyWaterTargetMl(String uid) => Stream.multi((c) {
    c.add(_targets[uid]);
    final sub = _tgtCtrl.stream.listen((_) => c.add(_targets[uid]));
    c.onCancel = sub.cancel;
  });

  @override
  Future<void> saveDailyWaterTargetMl(String uid, int targetMl) async {
    _targets[uid] = targetMl;
    _tgtCtrl.add(targetMl);
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('HydrationCalculator & WaterRecord model', () {
    test('validates WaterRecord, rejects invalid quantities, and serializes maps', () {
      expect(
        () => WaterRecord.validated(
          recordId: 'w1',
          quantityMl: 0,
          recordedAt: DateTime(2026, 12, 18),
        ),
        throwsFormatException,
      );
      expect(
        () => WaterRecord.validated(
          recordId: 'w1',
          quantityMl: -250,
          recordedAt: DateTime(2026, 12, 18),
        ),
        throwsFormatException,
      );
      expect(
        () => WaterRecord.validated(
          recordId: 'w1',
          quantityMl: 10001,
          recordedAt: DateTime(2026, 12, 18),
        ),
        throwsFormatException,
      );

      final rec = WaterRecord.validated(
        recordId: 'wat1',
        quantityMl: 500,
        recordedAt: DateTime(2026, 12, 18, 23, 59),
        notes: 'Late glass',
      );
      final map = rec.toCreateMap();
      expect(map['recordId'], 'wat1');
      expect(map['quantityMl'], 500);
      expect(map['recordDate'], '2026-12-18');
      expect(map['createdAt'], isA<FieldValue>());
      expect(map['updatedAt'], isA<FieldValue>());
    });

    test('computes daily total, remaining, completion %, exceeding target & missing target', () {
      final records = [
        WaterRecord.validated(
          recordId: 'w1',
          quantityMl: 500,
          recordedAt: DateTime(2026, 12, 18, 8, 0),
        ),
        WaterRecord.validated(
          recordId: 'w2',
          quantityMl: 750,
          recordedAt: DateTime(2026, 12, 18, 12, 0),
        ),
        WaterRecord.validated(
          recordId: 'w3',
          quantityMl: 300,
          recordedAt: DateTime(2026, 12, 17, 23, 59),
        ),
      ];

      final day = HydrationCalculator.summarizeDay(
        '2026-12-18',
        records,
        targetMl: 2000,
      );
      expect(day.totalMl, 1250);
      expect(day.remainingMl, 750);
      expect(day.completionPercent, closeTo(62.5, 0.001));
      expect(day.cappedProgress, closeTo(0.625, 0.001));
      expect(day.goalReached, isFalse);

      final exceeded = HydrationCalculator.summarizeDay(
        '2026-12-18',
        records,
        targetMl: 1000,
      );
      expect(exceeded.totalMl, 1250);
      expect(exceeded.remainingMl, 0);
      expect(exceeded.completionPercent, closeTo(125.0, 0.001));
      expect(exceeded.cappedProgress, 1.0);
      expect(exceeded.goalReached, isTrue);

      final noTarget = HydrationCalculator.summarizeDay('2026-12-18', records);
      expect(noTarget.remainingMl, isNull);
      expect(noTarget.completionPercent, isNull);

      final week = HydrationCalculator.summarizePeriod(
        records,
        endDate: DateTime(2026, 12, 18),
        days: 7,
      );
      expect(week.totalMl, 1550);
      expect(week.recordedDaysCount, 2);
      expect(week.averageRecordedDailyMl, closeTo(775.0, 0.001));
    });

    test('lazy FirestoreWaterRepository constructs without Firebase.initializeApp', () {
      expect(() => FirestoreWaterRepository(), returnsNormally);
    });
  });

  group('WaterViewModel CRUD, bottle, goal, date move & isolation', () {
    test('CRUD, quick-add, bottle preservation, date move, stale callback & delayed rejection', () async {
      final repo = _FakeWaterRepository();
      final vm = WaterViewModel(
        waterRepository: repo,
        guestDemoRepository: _FakeGuestDemoRepository(),
      );

      await vm.bindSession(uid: 'user-a', isGuest: false);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      await vm.quickAdd(250);
      await vm.setCustomBottleMl(600);
      await vm.logCustomBottle();
      await vm.saveDailyTargetMl(2000);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(vm.records.length, 2);
      expect(vm.selectedDaySummary.totalMl, 850);
      expect(vm.dailyTargetMl, 2000);

      // Changing bottle size affects future logs only; historical 600 ml record stays 600 ml
      await vm.setCustomBottleMl(750);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.records.any((r) => r.quantityMl == 600), isTrue);

      // Moving a record to yesterday recalculates both days
      final toMove = vm.records.first;
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      await vm.saveWaterRecord(
        existingRecordId: toMove.recordId,
        quantityMl: toMove.quantityMl,
        recordedAt: yesterday,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.selectedDaySummary.totalMl, 850 - toMove.quantityMl);

      // Delete record
      await vm.deleteWaterRecord(toMove.recordId);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.records.length, 1);

      // Account switch & stale callback protection
      await vm.bindSession(uid: 'user-b', isGuest: false);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.records, isEmpty);
      expect(vm.dailyTargetMl, isNull);
      expect(vm.customBottleMl, isNull);

      await repo.createWaterRecord(
        'user-a',
        WaterRecord.validated(
          recordId: 'stale-a',
          quantityMl: 500,
          recordedAt: DateTime.now(),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.records, isEmpty);

      // Logout cleanup
      await vm.bindSession(uid: null, isGuest: true);
      expect(vm.records, isEmpty);

      // Delayed offline write rejection callback
      final fsRepo = FirestoreWaterRepository();
      final vmFs = WaterViewModel(
        waterRepository: fsRepo,
        guestDemoRepository: _FakeGuestDemoRepository(),
      );
      fsRepo.onAsyncWriteError?.call(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      );
      expect(vmFs.errorMessage, isNotNull);
      vmFs.dispose();
      vm.dispose();
    });
  });

  group('Water Intake UI, routes, guest restrictions & responsiveness', () {
    test('RouteGuard allows Guest on /water-intake and protects /water-history', () {
      expect(RouteGuard.allows(AppRoutes.waterDashboard, AccessState.guest), isTrue);
      expect(RouteGuard.allows(AppRoutes.waterHistory, AccessState.guest), isFalse);
      expect(RouteGuard.allows(AppRoutes.waterHistory, AccessState.eligible), isTrue);
    });

    testWidgets('WaterDashboardScreen renders in Guest mode at 320x640 2.0x scale Dark theme', (
      t,
    ) async {
      final vm = WaterViewModel(
        waterRepository: _FakeWaterRepository(),
        guestDemoRepository: _FakeGuestDemoRepository(),
      );
      await vm.bindSession(uid: null, isGuest: true);

      await t.binding.setSurfaceSize(const Size(320, 640));
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(2.0)),
              child: WaterDashboardScreen(),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();

      expect(find.textContaining('Sample Guest Data'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Custom Amount'), 200);
      await t.ensureVisible(find.text('Custom Amount'));
      await t.pumpAndSettle();
      await t.tap(find.text('Custom Amount'));
      await t.pumpAndSettle();
      expect(find.text('Account required'), findsOneWidget);
      await t.tap(find.text('Continue as Guest'));
      await t.pumpAndSettle();

      expect(t.takeException(), isNull);
      await t.binding.setSurfaceSize(null);
      vm.dispose();
    });

    testWidgets('WaterHistoryScreen & WaterIntakeChart render cleanly', (t) async {
      final vm = WaterViewModel(
        waterRepository: _FakeWaterRepository(),
        guestDemoRepository: _FakeGuestDemoRepository(),
      );
      await vm.bindSession(uid: 'u1', isGuest: false);

      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const WaterHistoryScreen(),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('No water records'), findsOneWidget);

      final period = HydrationCalculator.summarizePeriod(
        [
          WaterRecord.validated(
            recordId: 'w1',
            quantityMl: 500,
            recordedAt: DateTime(2026, 12, 18, 9, 0),
          ),
        ],
        endDate: DateTime(2026, 12, 18),
        days: 7,
        targetMl: 2000,
      );
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: WaterIntakeChart(summary: period, targetMl: 2000)),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      vm.dispose();
    });
  });
}

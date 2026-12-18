import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitpulse/core/routes/app_routes.dart';
import 'package:fitpulse/core/routes/route_guard.dart';
import 'package:fitpulse/core/theme/app_theme.dart';
import 'package:fitpulse/features/guest/models/guest_demo_data.dart';
import 'package:fitpulse/features/guest/repositories/guest_demo_repository.dart';
import 'package:fitpulse/features/health/models/bmi_calculator.dart';
import 'package:fitpulse/features/health/models/weight_record.dart';
import 'package:fitpulse/features/health/repositories/weight_repository.dart';
import 'package:fitpulse/features/health/viewmodels/weight_viewmodel.dart';
import 'package:fitpulse/features/health/views/bmi_calculator_screen.dart';
import 'package:fitpulse/features/health/views/health_dashboard_tab.dart';
import 'package:fitpulse/features/health/views/weight_history_screen.dart';
import 'package:fitpulse/features/health/widgets/weight_trend_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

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

class _FakeWeightRepository implements WeightRepository {
  final Map<String, List<WeightRecord>> _store = {};
  final _ctrl = StreamController<List<WeightRecord>>.broadcast();

  @override
  Stream<List<WeightRecord>> watchWeightRecords(String uid) => Stream.multi((c) {
    c.add(List.unmodifiable(_store[uid] ?? const []));
    final sub = _ctrl.stream.listen(
      (_) => c.add(List.unmodifiable(_store[uid] ?? const [])),
    );
    c.onCancel = sub.cancel;
  });

  @override
  Future<void> createWeightRecord(String uid, WeightRecord record) async {
    final list = _store.putIfAbsent(uid, () => []);
    list.add(record);
    _ctrl.add(list);
  }

  @override
  Future<void> updateWeightRecord(String uid, WeightRecord record) async {
    final list = _store.putIfAbsent(uid, () => []);
    final idx = list.indexWhere((r) => r.recordId == record.recordId);
    if (idx >= 0) list[idx] = record;
    _ctrl.add(list);
  }

  @override
  Future<void> deleteWeightRecord(String uid, String recordId) async {
    final list = _store.putIfAbsent(uid, () => []);
    list.removeWhere((r) => r.recordId == recordId);
    _ctrl.add(list);
  }
}

void main() {
  group('BMI calculation engine & WeightRecord model', () {
    test('calculates BMI accurately and checks classification boundaries', () {
      final res = BmiCalculator.calculate(weightKg: 70, heightCm: 175)!;
      expect(res.bmi, closeTo(22.857142, 0.0001));
      expect(res.formattedBmi, '22.86');
      expect(res.classification, BmiClassification.normalWeight);

      expect(BmiCalculator.classify(18.4999), BmiClassification.underweight);
      expect(BmiCalculator.classify(18.5), BmiClassification.normalWeight);
      expect(BmiCalculator.classify(24.9999), BmiClassification.normalWeight);
      expect(BmiCalculator.classify(25.0), BmiClassification.overweight);
      expect(BmiCalculator.classify(29.9999), BmiClassification.overweight);
      expect(BmiCalculator.classify(30.0), BmiClassification.obesity);

      expect(BmiCalculator.calculate(weightKg: null, heightCm: 175), isNull);
      expect(BmiCalculator.calculate(weightKg: 70, heightCm: null), isNull);
      expect(BmiCalculator.calculate(weightKg: 0, heightCm: 175), isNull);
      expect(BmiCalculator.calculate(weightKg: -5, heightCm: 175), isNull);
      expect(BmiCalculator.calculate(weightKg: double.nan, heightCm: 175), isNull);
    });

    test('validates WeightRecord, rejects invalid values, and serializes maps', () {
      expect(
        () => WeightRecord.validated(
          recordId: 'w1',
          weightKg: 0,
          heightCmSnapshot: 175,
          recordedAt: DateTime(2026, 12, 18),
        ),
        throwsFormatException,
      );
      expect(
        () => WeightRecord.validated(
          recordId: 'w1',
          weightKg: 70,
          heightCmSnapshot: -10,
          recordedAt: DateTime(2026, 12, 18),
        ),
        throwsFormatException,
      );

      final rec = WeightRecord.validated(
        recordId: 'w1',
        weightKg: 70,
        heightCmSnapshot: 175,
        recordedAt: DateTime(2026, 12, 18, 8, 30),
        notes: 'Morning check-in',
      );
      final map = rec.toCreateMap();
      expect(map['recordId'], 'w1');
      expect(map['weightKg'], 70);
      expect(map['heightCmSnapshot'], 175);
      expect(map['recordDate'], '2026-12-18');
      expect(map['createdAt'], isA<FieldValue>());
      expect(map['updatedAt'], isA<FieldValue>());
      expect(rec.historicalBmi?.formattedBmi, '22.86');
    });

    test('WeightProgressCalculator handles empty, single, same-day, and window filtering', () {
      expect(
        WeightProgressCalculator.summarize(const []).latestRecord,
        isNull,
      );

      final r1 = WeightRecord.validated(
        recordId: 'r1',
        weightKg: 72.0,
        heightCmSnapshot: 175,
        recordedAt: DateTime(2026, 11, 1, 8, 0),
      );
      final r2 = WeightRecord.validated(
        recordId: 'r2',
        weightKg: 71.0,
        heightCmSnapshot: 175,
        recordedAt: DateTime(2026, 12, 18, 8, 0),
      );
      final r3 = WeightRecord.validated(
        recordId: 'r3',
        weightKg: 70.5,
        heightCmSnapshot: 175,
        recordedAt: DateTime(2026, 12, 18, 20, 0),
      );

      final single = WeightProgressCalculator.summarize([r1]);
      expect(single.latestRecord?.recordId, 'r1');
      expect(single.previousRecord, isNull);
      expect(single.weightChangeKg, isNull);

      final all = WeightProgressCalculator.summarize([r2, r1, r3]);
      expect(all.latestRecord?.recordId, 'r3');
      expect(all.previousRecord?.recordId, 'r2');
      expect(all.weightChangeKg, closeTo(-0.5, 0.001));

      final week = WeightProgressCalculator.summarize(
        [r1, r2, r3],
        now: DateTime(2026, 12, 18),
        daysWindow: 7,
      );
      expect(week.latestFirst.length, 2);
    });

    test('lazy FirestoreWeightRepository constructs without Firebase.initializeApp', () {
      expect(() => FirestoreWeightRepository(), returnsNormally);
    });
  });

  group('WeightViewModel CRUD, height snapshot preservation & account isolation', () {
    test('CRUD, height update preserving historical BMI, and logout/account-switch cleanup', () async {
      final repo = _FakeWeightRepository();
      final vm = WeightViewModel(
        weightRepository: repo,
        guestDemoRepository: _FakeGuestDemoRepository(),
      );

      await vm.bindSession(
        uid: 'user-a',
        isGuest: false,
        profileHeightCm: 175,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      await vm.saveWeightRecord(
        weightKg: 70.0,
        recordedAt: DateTime(2026, 12, 18, 8, 0),
        notes: 'Initial',
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.records.length, 1);
      expect(vm.currentBmi?.formattedBmi, '22.86');

      // Update profile height to 180 cm -> historical record keeps 175 cm snapshot & 22.86 BMI!
      await vm.updateHeightCm(180);
      expect(vm.profileHeightCm, 180);
      expect(vm.records.first.historicalBmi?.formattedBmi, '22.86');
      expect(vm.currentBmi?.formattedBmi, '21.60');

      // Edit weight record
      final existing = vm.records.first;
      await vm.saveWeightRecord(
        existingRecordId: existing.recordId,
        weightKg: 71.0,
        recordedAt: existing.recordedAt,
        heightCmSnapshotOverride: existing.heightCmSnapshot,
        notes: 'Edited',
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.records.first.weightKg, 71.0);
      expect(vm.records.first.notes, 'Edited');

      // Delete weight record
      await vm.deleteWeightRecord(existing.recordId);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.records, isEmpty);

      // Account switch & logout cleanup
      await vm.saveWeightRecord(
        weightKg: 72.0,
        recordedAt: DateTime(2026, 12, 18, 9, 0),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.records.length, 1);

      await vm.bindSession(uid: 'user-b', isGuest: false, profileHeightCm: 165);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.records, isEmpty);

      await vm.bindSession(uid: null, isGuest: true);
      expect(vm.records, isEmpty);
      vm.dispose();
    });

    test('protects against stale async callbacks, handles delayed offline rejection, and supports missing height', () async {
      final repo = _FakeWeightRepository();
      final vm = WeightViewModel(
        weightRepository: repo,
        guestDemoRepository: _FakeGuestDemoRepository(),
      );

      // Weight tracking without configured height: model & calculator handle null height safely
      final noHeightRec = WeightRecord.validated(
        recordId: 'nh1',
        weightKg: 68.0,
        heightCmSnapshot: null,
        recordedAt: DateTime(2026, 12, 18, 7, 0),
      );
      expect(noHeightRec.historicalBmi, isNull);
      expect(() => noHeightRec.toCreateMap(), throwsFormatException);

      // Stale user-a stream event ignored after switching to user-b
      await vm.bindSession(uid: 'user-a', isGuest: false, profileHeightCm: 175);
      await vm.bindSession(uid: 'user-b', isGuest: false, profileHeightCm: 165);
      await repo.createWeightRecord(
        'user-a',
        WeightRecord.validated(
          recordId: 'stale-a',
          weightKg: 88,
          heightCmSnapshot: 175,
          recordedAt: DateTime(2026, 12, 18),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(vm.records, isEmpty);

      // Delayed offline write rejection surfaces error via onAsyncWriteError without unhandled error
      final fsRepo = FirestoreWeightRepository();
      final vmWithFs = WeightViewModel(
        weightRepository: fsRepo,
        guestDemoRepository: _FakeGuestDemoRepository(),
      );
      fsRepo.onAsyncWriteError?.call(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      );
      expect(vmWithFs.errorMessage, isNotNull);
      vmWithFs.dispose();
      vm.dispose();
    });
  });

  group('Weight & BMI UI, routes, guest restrictions & responsiveness', () {
    test('RouteGuard allows Guest on /bmi-calculator and protects /weight-history', () {
      expect(RouteGuard.allows(AppRoutes.bmiCalculator, AccessState.guest), isTrue);
      expect(RouteGuard.allows(AppRoutes.weightHistory, AccessState.guest), isFalse);
      expect(RouteGuard.allows(AppRoutes.weightHistory, AccessState.eligible), isTrue);
    });

    testWidgets('HealthDashboardTab renders in Guest mode at 320x640 2.0x scale Dark theme', (
      t,
    ) async {
      final vm = WeightViewModel(
        weightRepository: _FakeWeightRepository(),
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
              child: Scaffold(body: HealthDashboardTab()),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();

      expect(find.textContaining('Sample Guest Data'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Add Weight'), 200);
      await t.tap(find.text('Add Weight'));
      await t.pumpAndSettle();
      expect(find.text('Account required'), findsOneWidget);
      await t.tap(find.text('Continue as Guest'));
      await t.pumpAndSettle();

      expect(t.takeException(), isNull);
      await t.binding.setSurfaceSize(null);
      vm.dispose();
    });

    testWidgets('BmiCalculatorScreen, WeightHistoryScreen & WeightTrendChart render and validate', (
      t,
    ) async {
      final vm = WeightViewModel(
        weightRepository: _FakeWeightRepository(),
        guestDemoRepository: _FakeGuestDemoRepository(),
      );
      await vm.bindSession(uid: null, isGuest: true);

      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const BmiCalculatorScreen(),
          ),
        ),
      );
      await t.pumpAndSettle();

      await t.enterText(find.widgetWithText(TextField, 'Weight (kg)'), '70');
      await t.enterText(find.widgetWithText(TextField, 'Height (cm)'), '175');
      await t.tap(find.text('Calculate BMI'));
      await t.pumpAndSettle();
      expect(find.text('22.86'), findsOneWidget);
      expect(find.text('Normal weight'), findsOneWidget);

      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const WeightHistoryScreen(),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('No weight records'), findsOneWidget);

      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: WeightTrendChart(
              recordsAsc: [
                WeightRecord.validated(
                  recordId: 'c1',
                  weightKg: 70,
                  heightCmSnapshot: 175,
                  recordedAt: DateTime(2026, 12, 18),
                ),
              ],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      vm.dispose();
    });
  });
}

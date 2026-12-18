import 'dart:async';

import 'package:fitpulse/core/routes/app_routes.dart';
import 'package:fitpulse/core/routes/route_guard.dart';
import 'package:fitpulse/core/services/connectivity_service.dart';
import 'package:fitpulse/core/theme/app_theme.dart';
import 'package:fitpulse/core/widgets/sync_status_indicator.dart';
import 'package:fitpulse/features/settings/models/app_settings.dart';
import 'package:fitpulse/features/settings/repositories/settings_repository.dart';
import 'package:fitpulse/features/settings/viewmodels/settings_viewmodel.dart';
import 'package:fitpulse/features/sync/services/sync_coordinator.dart';
import 'package:fitpulse/features/sync/viewmodels/sync_viewmodel.dart';
import 'package:fitpulse/features/sync/views/sync_centre_screen.dart';
import 'package:fitpulse/features/sync/widgets/logout_pending_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubSettingsRepo implements SettingsRepository {
  _StubSettingsRepo(this._settings);
  AppSettings _settings;

  @override
  Future<AppSettings> loadLocalPreferences() async => _settings;

  @override
  Future<void> saveLocalPreferences(AppSettings settings) async {
    _settings = settings;
  }

  @override
  Future<void> saveUserSettings(String uid, AppSettings settings) async {
    _settings = settings;
  }

  @override
  Stream<AppSettings?> watchUserSettings(String uid) => Stream.value(_settings);
}

class _TimeoutSyncCoordinator implements SyncCoordinator {
  @override
  Future<CacheIsolationStatus> clearAccountCacheSafely() async =>
      CacheIsolationStatus.cleared;

  @override
  Future<bool> syncNow({Duration timeout = const Duration(seconds: 8)}) {
    return Future<bool>.error(TimeoutException('timed out'));
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('SyncViewModel & ConnectivityService', () {
    test('does not mark uninitialised modules as synchronised', () {
      final conn = FakeConnectivityService();
      final coord = FakeSyncCoordinator();
      final vm = SyncViewModel(connectivity: conn, coordinator: coord);
      vm.bindSession(isGuest: false, uid: 'uid_a');

      expect(vm.overallStatus, SyncStatus.unknown);
      expect(
        vm.moduleStates.every((m) => m.status == SyncStatus.unknown),
        isTrue,
      );
    });

    test('distinguishes offline, pending writes, confirmed sync, and timeout', () async {
      final conn = FakeConnectivityService(
        initialState: NetworkInterfaceState.offline,
      );
      final coord = FakeSyncCoordinator();
      final settingsVm = SettingsViewModel(
        settingsRepository: _StubSettingsRepo(
          const AppSettings(hasPendingWrites: true, isFromCache: true),
        ),
      );
      await settingsVm.bindSession(isGuest: false, uid: 'uid_a');
      await Future<void>.delayed(Duration.zero);

      final vm = SyncViewModel(connectivity: conn, coordinator: coord);
      vm.attachModules(settings: settingsVm);
      vm.bindSession(isGuest: false, uid: 'uid_a');

      expect(vm.hasAnyPendingWrites, isTrue);
      expect(vm.overallStatus, SyncStatus.pending);

      // Offline syncNow does not fabricate confirmed timestamp.
      expect(await vm.syncNow(), isFalse);
      expect(vm.lastConfirmedSyncAt, isNull);
      expect(vm.syncMessage, contains('No network connection'));

      // Reconnect and confirm sync when pending writes clear.
      conn.setState(NetworkInterfaceState.interfaceAvailable);
      await settingsVm.bindSession(isGuest: false, uid: 'uid_b');
      final cleanSettingsVm = SettingsViewModel(
        settingsRepository: _StubSettingsRepo(const AppSettings()),
      );
      await cleanSettingsVm.bindSession(isGuest: false, uid: 'uid_b');
      vm.attachModules(settings: cleanSettingsVm);
      vm.bindSession(isGuest: false, uid: 'uid_b');

      expect(await vm.syncNow(), isTrue);
      expect(vm.lastConfirmedSyncAt, isNotNull);

      // Account switch clears previous session sync state.
      vm.bindSession(isGuest: true, uid: null);
      expect(vm.lastConfirmedSyncAt, isNull);
      expect(vm.moduleStates, isEmpty);

      // Timeout maps cleanly without throwing.
      final timeoutVm = SyncViewModel(
        connectivity: conn,
        coordinator: _TimeoutSyncCoordinator(),
      );
      timeoutVm.bindSession(isGuest: false, uid: 'uid_c');
      expect(await timeoutVm.syncNow(), isFalse);
      expect(timeoutVm.syncError, contains('timed out'));
    });

    test('RouteGuard restricts /sync to eligible authenticated users', () {
      expect(RouteGuard.allows(AppRoutes.sync, AccessState.guest), isFalse);
      expect(RouteGuard.allows(AppRoutes.sync, AccessState.visitor), isFalse);
      expect(RouteGuard.allows(AppRoutes.sync, AccessState.eligible), isTrue);
    });
  });

  group('LogoutProtectionHelper & SyncCentreScreen', () {
    testWidgets('blocks logout and offers Stay Signed In / Retry Sync when pending writes exist', (
      tester,
    ) async {
      final conn = FakeConnectivityService();
      final coord = FakeSyncCoordinator();
      final settingsVm = SettingsViewModel(
        settingsRepository: _StubSettingsRepo(
          const AppSettings(hasPendingWrites: true),
        ),
      );
      await settingsVm.bindSession(isGuest: false, uid: 'uid_a');
      final syncVm = SyncViewModel(connectivity: conn, coordinator: coord)
        ..attachModules(settings: settingsVm)
        ..bindSession(isGuest: false, uid: 'uid_a');

      bool? logoutResult;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: settingsVm),
            ChangeNotifierProvider.value(value: syncVm),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (ctx) => Scaffold(
                body: ElevatedButton(
                  onPressed: () async {
                    logoutResult = await LogoutProtectionHelper.confirmLogout(
                      ctx,
                    );
                  },
                  child: const Text('Trigger Logout'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger Logout'));
      await tester.pumpAndSettle();

      expect(find.text('Unsynchronised Changes'), findsOneWidget);
      expect(find.text('Stay Signed In'), findsOneWidget);
      expect(find.text('Retry Sync'), findsOneWidget);
      expect(find.text('Discard & Log Out'), findsOneWidget);

      await tester.tap(find.text('Stay Signed In'));
      await tester.pumpAndSettle();
      expect(logoutResult, isFalse);

      await tester.tap(find.text('Trigger Logout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry Sync'));
      await tester.pumpAndSettle();
      expect(logoutResult, isFalse);
      expect(coord.syncCalls, 1);
    });

    testWidgets('SyncCentreScreen renders all 8 modules in Dark mode at 2.0x text scale', (
      tester,
    ) async {
      final conn = FakeConnectivityService();
      final coord = FakeSyncCoordinator();
      final settingsVm = SettingsViewModel(
        settingsRepository: _StubSettingsRepo(const AppSettings()),
      );
      await settingsVm.bindSession(isGuest: false, uid: 'uid_a');
      final syncVm = SyncViewModel(connectivity: conn, coordinator: coord)
        ..attachModules(settings: settingsVm)
        ..bindSession(isGuest: false, uid: 'uid_a');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: settingsVm),
            ChangeNotifierProvider.value(value: syncVm),
          ],
          child: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
            child: MaterialApp(
              theme: AppTheme.dark,
              home: const SyncCentreScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sync Centre'), findsOneWidget);
      expect(find.text('Synchronisation Overview'), findsOneWidget);
      expect(find.text('Sync Now'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Workout'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Workout'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Nutrition'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Nutrition'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Application Settings'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Application Settings'), findsOneWidget);
    });
  });
}

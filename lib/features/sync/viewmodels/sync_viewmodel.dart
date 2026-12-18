import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/connectivity_service.dart';
import '../../../core/widgets/sync_status_indicator.dart';
import '../../auth/viewmodels/auth_session_controller.dart';
import '../../goals/viewmodels/goals_viewmodel.dart';
import '../../health/viewmodels/sleep_viewmodel.dart';
import '../../health/viewmodels/water_viewmodel.dart';
import '../../health/viewmodels/weight_viewmodel.dart';
import '../../nutrition/viewmodels/nutrition_viewmodel.dart';
import '../../settings/viewmodels/settings_viewmodel.dart';
import '../../workout/viewmodels/workout_viewmodel.dart';
import '../models/sync_models.dart';
import '../services/sync_coordinator.dart';

/// Aggregates connectivity and per-module Firestore metadata into an honest
/// synchronisation state for [SyncCentreScreen] and logout protection.
class SyncViewModel extends ChangeNotifier {
  SyncViewModel({
    required ConnectivityService connectivity,
    required SyncCoordinator coordinator,
  }) : _connectivity = connectivity, // ignore: prefer_initializing_formals
       _coordinator = coordinator { // ignore: prefer_initializing_formals
    _connectivity.addListener(_onDependencyChanged);
  }

  final ConnectivityService _connectivity;
  final SyncCoordinator _coordinator;

  bool _isGuest = false;
  String? _uid;
  bool _isSyncing = false;
  DateTime? _lastConfirmedSyncAt;
  String? _syncMessage;
  String? _syncError;

  WorkoutViewModel? _workout;
  NutritionViewModel? _nutrition;
  WeightViewModel? _weight;
  WaterViewModel? _water;
  SleepViewModel? _sleep;
  GoalsViewModel? _goals;
  SettingsViewModel? _settings;
  AuthSessionController? _session;

  bool get isGuest => _isGuest;
  String? get uid => _uid;
  bool get isSyncing => _isSyncing;
  DateTime? get lastConfirmedSyncAt => _lastConfirmedSyncAt;
  String? get syncMessage => _syncMessage;
  String? get syncError => _syncError;
  NetworkInterfaceState get networkState => _connectivity.state;

  void attachModules({
    WorkoutViewModel? workout,
    NutritionViewModel? nutrition,
    WeightViewModel? weight,
    WaterViewModel? water,
    SleepViewModel? sleep,
    GoalsViewModel? goals,
    SettingsViewModel? settings,
    AuthSessionController? session,
  }) {
    _workout = workout;
    _nutrition = nutrition;
    _weight = weight;
    _water = water;
    _sleep = sleep;
    _goals = goals;
    _settings = settings;
    _session = session;
  }

  void bindSession({required bool isGuest, required String? uid}) {
    if (_isGuest == isGuest && _uid == uid) return;
    _isGuest = isGuest;
    _uid = uid;
    _isSyncing = false;
    _lastConfirmedSyncAt = null;
    _syncMessage = null;
    _syncError = null;
    notifyListeners();
  }

  void notifyModuleUpdated() => notifyListeners();

  void _onDependencyChanged() => notifyListeners();

  List<ModuleSyncState> get moduleStates {
    if (_isGuest || _uid == null || _uid!.isEmpty) {
      return const [];
    }
    return [
      _buildState(
        id: SyncModuleId.workout,
        initialized: _workout != null && !_workout!.isLoading,
        hasPending: _workout?.hasPendingWrites ?? false,
        isFromCache:
            _workout?.sessions.any(
                  (s) => s.syncMetadata?.isFromCache ?? false,
                ) ==
                true ||
            _workout?.plans.any((p) => p.syncMetadata?.isFromCache ?? false) ==
                true,
        error: _workout?.errorMessage,
      ),
      _buildState(
        id: SyncModuleId.nutrition,
        initialized: _nutrition != null && !_nutrition!.isLoading,
        hasPending: _nutrition?.hasPendingWrites ?? false,
        isFromCache:
            _nutrition?.mealRecords.any(
              (m) => m.syncMetadata?.isFromCache ?? false,
            ) ==
            true,
        error: _nutrition?.errorMessage,
      ),
      _buildState(
        id: SyncModuleId.weight,
        initialized: _weight != null && !_weight!.isLoading,
        hasPending: _weight?.hasPendingWrites ?? false,
        isFromCache:
            _weight?.records.any((r) => r.syncMetadata?.isFromCache ?? false) ==
            true,
        error: _weight?.errorMessage,
      ),
      _buildState(
        id: SyncModuleId.water,
        initialized: _water != null && !_water!.isLoading,
        hasPending: _water?.hasPendingWrites ?? false,
        isFromCache:
            _water?.records.any((r) => r.syncMetadata?.isFromCache ?? false) ==
            true,
        error: _water?.errorMessage,
      ),
      _buildState(
        id: SyncModuleId.sleep,
        initialized: _sleep != null && !_sleep!.isLoading,
        hasPending: _sleep?.hasPendingWrites ?? false,
        isFromCache: _sleep?.isFromCache ?? false,
        error: _sleep?.errorMessage ?? _sleep?.syncMessage,
      ),
      _buildState(
        id: SyncModuleId.goals,
        initialized: _goals != null && !_goals!.isLoading,
        hasPending: _goals?.hasPendingWrites ?? false,
        isFromCache: _goals?.isFromCache ?? false,
        error: _goals?.errorMessage ?? _goals?.syncMessage,
      ),
      _buildState(
        id: SyncModuleId.profile,
        initialized: _session?.profile != null,
        hasPending: false,
        isFromCache: false,
        error: _session?.errorMessage,
      ),
      _buildState(
        id: SyncModuleId.settings,
        initialized: _settings != null && !_settings!.isLoading,
        hasPending: _settings?.hasPendingWrites ?? false,
        isFromCache: _settings?.isFromCache ?? false,
        error: _settings?.errorMessage ?? _settings?.syncMessage,
      ),
    ];
  }

  ModuleSyncState _buildState({
    required SyncModuleId id,
    required bool initialized,
    required bool hasPending,
    required bool isFromCache,
    String? error,
  }) {
    if (!initialized) {
      return ModuleSyncState(
        id: id,
        status: SyncStatus.unknown,
        initialized: false,
        hasPendingWrites: false,
        isFromCache: false,
        detail: 'Not yet loaded in this session.',
      );
    }
    if (error != null && error.isNotEmpty) {
      return ModuleSyncState(
        id: id,
        status: SyncStatus.error,
        initialized: true,
        hasPendingWrites: hasPending,
        isFromCache: isFromCache,
        errorMessage: error,
        detail: error,
      );
    }
    if (hasPending) {
      return ModuleSyncState(
        id: id,
        status: SyncStatus.pending,
        initialized: true,
        hasPendingWrites: true,
        isFromCache: isFromCache,
        detail: _connectivity.isOffline
            ? 'Pending local changes (waiting for connection).'
            : 'Pending changes awaiting server acknowledgement.',
      );
    }
    if (_connectivity.isOffline || isFromCache) {
      return ModuleSyncState(
        id: id,
        status: SyncStatus.offline,
        initialized: true,
        hasPendingWrites: false,
        isFromCache: true,
        detail: 'Showing cached local records.',
      );
    }
    return ModuleSyncState(
      id: id,
      status: SyncStatus.synchronised,
      initialized: true,
      hasPendingWrites: false,
      isFromCache: false,
      detail: 'Server-confirmed.',
    );
  }

  bool get hasAnyPendingWrites =>
      !_isGuest && moduleStates.any((m) => m.hasPendingWrites);

  bool get hasAnyCachedData =>
      !_isGuest && moduleStates.any((m) => m.isFromCache);

  bool get hasAnyError =>
      !_isGuest && moduleStates.any((m) => m.status == SyncStatus.error);

  SyncStatus get overallStatus {
    if (_isGuest || _uid == null || _uid!.isEmpty) return SyncStatus.unknown;
    if (_isSyncing) return SyncStatus.syncing;
    final states = moduleStates;
    if (states.isEmpty || states.every((m) => !m.initialized)) {
      return SyncStatus.unknown;
    }
    if (hasAnyError) return SyncStatus.error;
    if (hasAnyPendingWrites) return SyncStatus.pending;
    if (_connectivity.isOffline || hasAnyCachedData) return SyncStatus.offline;
    if (states.every((m) => m.initialized && m.status == SyncStatus.synchronised)) {
      return SyncStatus.synchronised;
    }
    return SyncStatus.online;
  }

  Future<bool> syncNow() async {
    if (_isGuest || _uid == null || _uid!.isEmpty || _isSyncing) {
      return false;
    }
    _isSyncing = true;
    _syncError = null;
    _syncMessage = null;
    notifyListeners();

    try {
      final net = await _connectivity.checkNow();
      if (net == NetworkInterfaceState.offline) {
        _syncMessage =
            'No network connection. Local changes remain queued and will sync automatically when you reconnect.';
        return false;
      }
      final ok = await _coordinator.syncNow();
      if (!ok) {
        _syncError =
            'Cloud synchronisation is unavailable right now. Pending changes remain saved locally.';
        return false;
      }
      if (hasAnyPendingWrites) {
        _syncMessage =
            'Some changes are still pending server acknowledgement.';
        return false;
      }
      _lastConfirmedSyncAt = DateTime.now();
      _syncMessage = 'Pending writes acknowledged by server.';
      return true;
    } on TimeoutException {
      _syncError =
          'Synchronisation timed out. Your changes remain saved locally and will retry automatically.';
      return false;
    } catch (_) {
      _syncError =
          'Could not confirm server synchronisation right now. Local data is preserved.';
      return false;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _connectivity.removeListener(_onDependencyChanged);
    super.dispose();
  }
}

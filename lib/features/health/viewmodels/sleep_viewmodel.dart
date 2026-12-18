import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/data/firestore_helpers.dart';
import '../../../core/utils/date_time_utils.dart';
import '../models/sleep_calculator.dart';
import '../models/sleep_record.dart';
import '../repositories/sleep_repository.dart';

/// Guest sample data for Sleep Dashboard preview.
class SleepGuestDemoData {
  const SleepGuestDemoData({
    required this.label,
    required this.disclaimer,
    required this.records,
    required this.targetMinutes,
  });

  final String label;
  final String disclaimer;
  final List<SleepRecord> records;
  final int targetMinutes;
}

/// ViewModel managing M07.6 Sleep Tracking state, CRUD, goal integration,
/// date filtering, and chart/analytics summaries.
class SleepViewModel extends ChangeNotifier {
  SleepViewModel({required SleepRepository sleepRepository})
    : _repo = sleepRepository {
    if (_repo is FirestoreSleepRepository) {
      _repo.onAsyncWriteError = _handleAsyncWriteError;
    }
  }

  final SleepRepository _repo;
  final SubscriptionBag _subs = SubscriptionBag();

  bool _isGuest = false;
  String? _uid;
  int _sessionEpoch = 0;

  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;
  String? _syncMessage;
  List<SleepRecord> _records = const [];
  int? _dailyTargetMinutes;
  SleepGuestDemoData? _guestDemo;
  String _selectedDate = FitPulseDateTime.formatLocalDate(DateTime.now());
  SleepHistoryPeriod _historyPeriod = SleepHistoryPeriod.last30Days;

  bool get isGuest => _isGuest;
  String? get uid => _uid;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;
  String? get syncMessage => _syncMessage;
  String get selectedDate => _selectedDate;
  SleepHistoryPeriod get historyPeriod => _historyPeriod;

  List<SleepRecord> get records =>
      _isGuest ? (_guestDemo?.records ?? const []) : _records;

  int? get dailyTargetMinutes =>
      _isGuest ? _guestDemo?.targetMinutes : _dailyTargetMinutes;

  SleepGuestDemoData? get guestDemo => _guestDemo;

  bool get hasPendingWrites =>
      !_isGuest && _records.any((r) => r.hasPendingWrites);

  bool get isFromCache => !_isGuest && _records.any((r) => r.isFromCache);

  SleepDailySummary get selectedDateSummary => SleepCalculator.summarizeDate(
    date: _selectedDate,
    allRecords: records,
    targetMinutes: dailyTargetMinutes,
  );

  SleepRecord? get latestRecord => records.isEmpty ? null : records.first;

  SleepAnalyticsSummary get analytics7Days =>
      SleepCalculator.summarizeAnalytics(filterByDays(7));

  SleepAnalyticsSummary get analytics30Days =>
      SleepCalculator.summarizeAnalytics(filterByDays(30));

  List<SleepRecord> get filteredHistoryRecords {
    switch (_historyPeriod) {
      case SleepHistoryPeriod.today:
        final today = FitPulseDateTime.formatLocalDate(DateTime.now());
        return records.where((r) => r.sleepDate == today).toList();
      case SleepHistoryPeriod.last7Days:
        return filterByDays(7);
      case SleepHistoryPeriod.last30Days:
        return filterByDays(30);
      case SleepHistoryPeriod.all:
        return records;
    }
  }

  List<SleepRecord> filterByDays(int days) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final cutoff = today.subtract(Duration(days: days - 1));
    final cutoffStr = FitPulseDateTime.formatLocalDate(cutoff);
    return records
        .where((r) => r.sleepDate.compareTo(cutoffStr) >= 0)
        .toList();
  }

  /// Returns ordered daily totals for the last [days] days (`YYYY-MM-DD`).
  /// Days with no recorded sleep map to `null` (distinct from recorded sleep).
  Map<String, int?> chartSeries(int days) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final windowed = filterByDays(days);
    final summary = SleepCalculator.summarizeAnalytics(windowed);
    final series = <String, int?>{};
    for (var i = days - 1; i >= 0; i--) {
      final date = FitPulseDateTime.formatLocalDate(
        today.subtract(Duration(days: i)),
      );
      series[date] = summary.dailyTotals[date];
    }
    return series;
  }

  void selectDate(String date) {
    if (_selectedDate == date) return;
    _selectedDate = date;
    notifyListeners();
  }

  void shiftSelectedDate(int deltaDays) {
    final parsed = DateTime.tryParse(_selectedDate) ?? DateTime.now();
    final next = parsed.add(Duration(days: deltaDays));
    final nextStr = FitPulseDateTime.formatLocalDate(next);
    final todayStr = FitPulseDateTime.formatLocalDate(DateTime.now());
    if (nextStr.compareTo(todayStr) > 0) return;
    _selectedDate = nextStr;
    notifyListeners();
  }

  void setHistoryPeriod(SleepHistoryPeriod period) {
    if (_historyPeriod == period) return;
    _historyPeriod = period;
    notifyListeners();
  }

  void clearSyncMessage() {
    _syncMessage = null;
    notifyListeners();
  }

  void _handleAsyncWriteError(Object error) {
    _syncMessage = 'Pending write failed to sync: $error';
    notifyListeners();
  }

  /// Binds the ViewModel to the current authentication session.
  /// Clears all account-specific state when switching users or signing out.
  Future<void> bindSession({required bool isGuest, required String? uid}) async {
    if (_isGuest == isGuest && _uid == uid) return;
    _sessionEpoch++;
    _subs.clear();
    _isGuest = isGuest;
    _uid = uid;
    _records = const [];
    _dailyTargetMinutes = null;
    _errorMessage = null;
    _syncMessage = null;
    _isLoading = false;
    _isSaving = false;
    if (!isGuest) {
      _guestDemo = null;
    }
    notifyListeners();
    await load();
  }

  Future<void> load() async {
    final epoch = _sessionEpoch;
    final boundUid = _uid;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    if (_isGuest) {
      try {
        await _loadGuestDemo(epoch);
      } catch (e) {
        if (epoch != _sessionEpoch) return;
        _errorMessage = e.toString();
      } finally {
        if (epoch == _sessionEpoch) {
          _isLoading = false;
          notifyListeners();
        }
      }
      return;
    }

    if (boundUid == null || boundUid.isEmpty) {
      _isLoading = false;
      notifyListeners();
      return;
    }

    _subs.clear();
    _subs.add(
      _repo.watchSleepRecords(boundUid).listen(
        (items) {
          if (epoch != _sessionEpoch || _uid != boundUid) return;
          _records = items;
          _isLoading = false;
          _errorMessage = null;
          notifyListeners();
        },
        onError: (Object e) {
          if (epoch != _sessionEpoch || _uid != boundUid) return;
          _isLoading = false;
          _errorMessage = e.toString();
          notifyListeners();
        },
      ),
    );
    _subs.add(
      _repo.watchDailySleepTargetMinutes(boundUid).listen(
        (target) {
          if (epoch != _sessionEpoch || _uid != boundUid) return;
          _dailyTargetMinutes = target;
          notifyListeners();
        },
        onError: (Object _) {
          // Non-fatal: goal remains unconfigured if unreadable.
        },
      ),
    );
  }

  Future<void> _loadGuestDemo(int epoch) async {
    try {
      final raw = await rootBundle.loadString('assets/data/guest_demo_data.json');
      if (epoch != _sessionEpoch) return;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final profile = (json['guestProfile'] as Map<String, dynamic>?) ?? {};
      final summary = (json['dashboardSummary'] as Map<String, dynamic>?) ?? {};
      final lastSleep = (summary['lastSleepMinutes'] as num?)?.toInt() ?? 450;
      final target = (summary['sleepTargetMinutes'] as num?)?.toInt() ?? 480;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 6, 30);

      final demoRecords = <SleepRecord>[];
      final sampleDurations = [
        lastSleep,
        465,
        420,
        495,
        440,
        480,
        455,
      ];
      final sampleQualities = [4, 4, 3, 5, 4, 5, 4];
      for (var i = 0; i < sampleDurations.length; i++) {
        final wake = today.subtract(Duration(days: i));
        final dur = sampleDurations[i];
        final bed = wake.subtract(Duration(minutes: dur));
        demoRecords.add(
          SleepRecord(
            recordId: 'guest_sleep_$i',
            bedtime: bed,
            wakeUpTime: wake,
            sleepDate: FitPulseDateTime.formatLocalDate(wake),
            awakeDurationMinutes: 0,
            sleepDurationMinutes: dur,
            sleepQuality: sampleQualities[i],
            notes: i == 0 ? 'Fictional sample sleep record' : null,
          ),
        );
      }

      _guestDemo = SleepGuestDemoData(
        label: (profile['label'] as String?) ?? 'Fictional Sample Data',
        disclaimer:
            (profile['disclaimer'] as String?) ??
            'Guest mode uses local fictional sample data only.',
        records: demoRecords,
        targetMinutes: target,
      );
    } catch (_) {
      if (epoch != _sessionEpoch) return;
      final now = DateTime.now();
      final wake = DateTime(now.year, now.month, now.day, 6, 30);
      final bed = wake.subtract(const Duration(minutes: 450));
      _guestDemo = SleepGuestDemoData(
        label: 'Fictional Sample Data',
        disclaimer: 'Guest mode uses local fictional sample data only.',
        records: [
          SleepRecord(
            recordId: 'guest_sleep_0',
            bedtime: bed,
            wakeUpTime: wake,
            sleepDate: FitPulseDateTime.formatLocalDate(wake),
            awakeDurationMinutes: 0,
            sleepDurationMinutes: 450,
            sleepQuality: 4,
          ),
        ],
        targetMinutes: 480,
      );
    }
  }

  /// Creates a new sleep record for the authenticated user.
  Future<bool> createSleepRecord({
    required DateTime bedtime,
    required DateTime wakeUpTime,
    int awakeDurationMinutes = 0,
    int? sleepQuality,
    String? notes,
  }) async {
    final boundUid = _uid;
    final epoch = _sessionEpoch;
    if (_isGuest || boundUid == null || _isSaving) return false;

    final validation = SleepCalculator.validateSleepInterval(
      bedtime: bedtime,
      wakeUpTime: wakeUpTime,
      awakeDurationMinutes: awakeDurationMinutes,
    );
    if (validation != null) {
      _errorMessage = validation;
      notifyListeners();
      return false;
    }

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final duration = SleepCalculator.calculateSleepDurationMinutes(
        bedtime: bedtime,
        wakeUpTime: wakeUpTime,
        awakeDurationMinutes: awakeDurationMinutes,
      );
      final sleepDate = SleepCalculator.attributeSleepDate(wakeUpTime);
      final record = SleepRecord(
        recordId: FirestoreUserScope.generateStableId('sleep'),
        bedtime: bedtime,
        wakeUpTime: wakeUpTime,
        sleepDate: sleepDate,
        awakeDurationMinutes: awakeDurationMinutes,
        sleepDurationMinutes: duration,
        sleepQuality: sleepQuality,
        notes: notes,
      );
      await _repo.createSleepRecord(boundUid, record);
      if (epoch == _sessionEpoch) {
        _selectedDate = sleepDate;
      }
      return true;
    } catch (e) {
      if (epoch == _sessionEpoch) {
        _errorMessage = e.toString();
      }
      return false;
    } finally {
      if (epoch == _sessionEpoch) {
        _isSaving = false;
        notifyListeners();
      }
    }
  }

  /// Updates an existing sleep record while preserving `recordId` and `createdAt`.
  Future<bool> updateSleepRecord({
    required SleepRecord existing,
    required DateTime bedtime,
    required DateTime wakeUpTime,
    int awakeDurationMinutes = 0,
    int? sleepQuality,
    String? notes,
  }) async {
    final boundUid = _uid;
    final epoch = _sessionEpoch;
    if (_isGuest || boundUid == null || _isSaving) return false;

    final validation = SleepCalculator.validateSleepInterval(
      bedtime: bedtime,
      wakeUpTime: wakeUpTime,
      awakeDurationMinutes: awakeDurationMinutes,
    );
    if (validation != null) {
      _errorMessage = validation;
      notifyListeners();
      return false;
    }

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final duration = SleepCalculator.calculateSleepDurationMinutes(
        bedtime: bedtime,
        wakeUpTime: wakeUpTime,
        awakeDurationMinutes: awakeDurationMinutes,
      );
      final sleepDate = SleepCalculator.attributeSleepDate(wakeUpTime);
      final updated = existing.copyWith(
        bedtime: bedtime,
        wakeUpTime: wakeUpTime,
        sleepDate: sleepDate,
        awakeDurationMinutes: awakeDurationMinutes,
        sleepDurationMinutes: duration,
        sleepQuality: sleepQuality,
        clearSleepQuality: sleepQuality == null,
        notes: notes,
        clearNotes: notes == null || notes.trim().isEmpty,
      );
      await _repo.updateSleepRecord(boundUid, updated);
      return true;
    } catch (e) {
      if (epoch == _sessionEpoch) {
        _errorMessage = e.toString();
      }
      return false;
    } finally {
      if (epoch == _sessionEpoch) {
        _isSaving = false;
        notifyListeners();
      }
    }
  }

  /// Deletes a sleep record by ID.
  Future<bool> deleteSleepRecord(String recordId) async {
    final boundUid = _uid;
    final epoch = _sessionEpoch;
    if (_isGuest || boundUid == null || _isSaving) return false;

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _repo.deleteSleepRecord(boundUid, recordId);
      return true;
    } catch (e) {
      if (epoch == _sessionEpoch) {
        _errorMessage = e.toString();
      }
      return false;
    } finally {
      if (epoch == _sessionEpoch) {
        _isSaving = false;
        notifyListeners();
      }
    }
  }

  /// Saves the user's daily sleep target in minutes (`goal_daily_sleep`).
  Future<bool> saveDailySleepTargetMinutes(int targetMinutes) async {
    final boundUid = _uid;
    final epoch = _sessionEpoch;
    if (_isGuest || boundUid == null || _isSaving) return false;

    final err = SleepCalculator.validateGoalMinutes(targetMinutes);
    if (err != null) {
      _errorMessage = err;
      notifyListeners();
      return false;
    }

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _repo.saveDailySleepTargetMinutes(boundUid, targetMinutes);
      return true;
    } catch (e) {
      if (epoch == _sessionEpoch) {
        _errorMessage = e.toString();
      }
      return false;
    } finally {
      if (epoch == _sessionEpoch) {
        _isSaving = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _subs.clear();
    super.dispose();
  }
}

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/data/firestore_helpers.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/value_validators.dart';
import '../../guest/models/guest_demo_data.dart';
import '../../guest/repositories/guest_demo_repository.dart';
import '../models/hydration_calculator.dart';
import '../models/water_record.dart';
import '../repositories/water_repository.dart';

/// Coordinates Water Intake Dashboard, Quick-Add, Custom Amount, Custom Bottle,
/// Daily Hydration Goal, Charts, History, and Guest Demo Mode.
class WaterViewModel extends ChangeNotifier {
  WaterViewModel({
    required WaterRepository waterRepository,
    GuestDemoRepository? guestDemoRepository,
  }) : _waterRepo = waterRepository,
       _guestDemoRepo = guestDemoRepository ?? AssetGuestDemoRepository() {
    if (_waterRepo is FirestoreWaterRepository) {
      _waterRepo.onAsyncWriteError = (Object e) {
        _errorMessage = RepositoryErrorMapper.map(e).message;
        _safeNotify();
      };
    }
  }

  static const int maxBottleCapacityMl = 5000;
  static const int maxDailyTargetMl = 15000;

  final WaterRepository _waterRepo;
  final GuestDemoRepository _guestDemoRepo;
  final SubscriptionBag _subs = SubscriptionBag();

  String? _uid;
  bool _isGuest = true;
  String _selectedDate = FitPulseDateTime.formatLocalDate(DateTime.now());
  int _chartDays = 7;
  bool _isLoading = false;
  bool _isSaving = false;
  bool _disposed = false;
  String? _errorMessage;

  List<WaterRecord> _records = const [];
  int? _dailyTargetMl;
  int? _customBottleMl;
  GuestDemoData? _guestDemo;
  int _guestDemoAddedMl = 0;

  String? get currentUid => _uid;
  bool get isGuest => _isGuest;
  String get selectedDate => _selectedDate;
  int get chartDays => _chartDays;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;
  List<WaterRecord> get records => _records;
  int? get dailyTargetMl => _dailyTargetMl;
  int? get customBottleMl => _customBottleMl;
  GuestDemoData? get guestDemo => _guestDemo;
  int get guestDemoAddedMl => _guestDemoAddedMl;

  bool get hasPendingWrites =>
      _records.any((r) => r.syncMetadata?.hasPendingWrites == true);

  bool get hasCachedOnlyData =>
      _records.any((r) => r.syncMetadata?.isFromCache == true);

  DailyWaterSummary get selectedDaySummary => HydrationCalculator.summarizeDay(
    _selectedDate,
    _records,
    targetMl: _dailyTargetMl,
  );

  WaterPeriodSummary get chartSummary {
    final end =
        FitPulseDateTime.tryParseLocalDate(_selectedDate) ?? DateTime.now();
    return HydrationCalculator.summarizePeriod(
      _records,
      endDate: end,
      days: _chartDays,
      targetMl: _dailyTargetMl,
    );
  }

  List<WaterRecord> get recordsForSelectedDate =>
      _records.where((r) => r.recordDate == _selectedDate).toList();

  void setSelectedDate(String dateKey) {
    if (FitPulseDateTime.tryParseLocalDate(dateKey) == null) return;
    if (_selectedDate == dateKey) return;
    _selectedDate = dateKey;
    _safeNotify();
  }

  void shiftSelectedDate(int days) {
    final base =
        FitPulseDateTime.tryParseLocalDate(_selectedDate) ?? DateTime.now();
    _selectedDate = FitPulseDateTime.formatLocalDate(
      base.add(Duration(days: days)),
    );
    _safeNotify();
  }

  void setChartDays(int days) {
    if (days != 7 && days != 30) return;
    if (_chartDays == days) return;
    _chartDays = days;
    _safeNotify();
  }

  void addGuestDemoWater(int ml) {
    if (!_isGuest || ml <= 0) return;
    _guestDemoAddedMl += ml;
    _safeNotify();
  }

  Future<void> bindSession({
    required String? uid,
    required bool isGuest,
  }) async {
    if (_uid == uid && _isGuest == isGuest && (_records.isNotEmpty || _guestDemo != null)) {
      return;
    }
    await _subs.clear();
    _uid = uid;
    _isGuest = isGuest;
    _records = const [];
    _dailyTargetMl = null;
    _customBottleMl = null;
    _guestDemo = null;
    _guestDemoAddedMl = 0;
    _errorMessage = null;
    await load();
  }

  Future<void> load() async {
    _isLoading = true;
    _errorMessage = null;
    _safeNotify();
    try {
      if (_isGuest) {
        _guestDemo = await _guestDemoRepo.getDemoData();
      } else if (_uid != null && _uid!.isNotEmpty) {
        await _subs.clear();
        final currentUid = _uid!;
        try {
          final prefs = await SharedPreferences.getInstance();
          if (_uid != currentUid) return;
          _customBottleMl = prefs.getInt('water_bottle_ml_$currentUid');
        } catch (_) {}

        _subs.add(
          _waterRepo
              .watchWaterRecords(currentUid)
              .listen(
                (list) {
                  if (_uid != currentUid) return;
                  _records = list;
                  _safeNotify();
                },
                onError: (Object e) {
                  if (_uid != currentUid) return;
                  _errorMessage = RepositoryErrorMapper.map(e).message;
                  _safeNotify();
                },
              ),
        );
        _subs.add(
          _waterRepo
              .watchDailyWaterTargetMl(currentUid)
              .listen(
                (target) {
                  if (_uid != currentUid) return;
                  _dailyTargetMl = target;
                  _safeNotify();
                },
                onError: (Object e) {
                  if (_uid != currentUid) return;
                  _errorMessage = RepositoryErrorMapper.map(e).message;
                  _safeNotify();
                },
              ),
        );
      }
    } catch (e) {
      _errorMessage = RepositoryErrorMapper.map(e).message;
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  String _requireUid() => FirestoreUserScope.requireUid(_uid);

  Future<void> _runMutation(Future<void> Function(String uid) action) async {
    if (_isSaving) return;
    _isSaving = true;
    _errorMessage = null;
    _safeNotify();
    try {
      final currentUid = _requireUid();
      await action(currentUid);
    } catch (e) {
      _errorMessage = RepositoryErrorMapper.map(e).message;
      rethrow;
    } finally {
      _isSaving = false;
      _safeNotify();
    }
  }

  Future<void> quickAdd(int ml) {
    final now = DateTime.now();
    final selected = FitPulseDateTime.tryParseLocalDate(_selectedDate);
    final recordedAt = selected == null
        ? now
        : DateTime(
            selected.year,
            selected.month,
            selected.day,
            now.hour,
            now.minute,
            now.second,
          );
    return saveWaterRecord(quantityMl: ml, recordedAt: recordedAt);
  }

  Future<void> logCustomBottle() {
    final bottle = _customBottleMl;
    if (bottle == null || bottle <= 0) {
      throw const FormatException('Please configure a custom bottle size first.');
    }
    return quickAdd(bottle);
  }

  Future<void> saveWaterRecord({
    String? existingRecordId,
    required int quantityMl,
    required DateTime recordedAt,
    String? notes,
  }) async {
    final id = existingRecordId ?? FirestoreUserScope.generateStableId('wat');
    final model = WaterRecord.validated(
      recordId: id,
      quantityMl: quantityMl,
      recordedAt: recordedAt,
      recordDate: FitPulseDateTime.formatLocalDate(recordedAt),
      notes: notes,
    );
    await _runMutation((uid) async {
      if (existingRecordId == null) {
        await _waterRepo.createWaterRecord(uid, model);
      } else {
        await _waterRepo.updateWaterRecord(uid, model);
      }
    });
  }

  Future<void> deleteWaterRecord(String recordId) =>
      _runMutation((uid) => _waterRepo.deleteWaterRecord(uid, recordId));

  Future<void> setCustomBottleMl(int ml) async {
    final clean = ValueValidators.requirePositiveInt(
      ml,
      label: 'Bottle capacity (ml)',
    );
    if (clean > maxBottleCapacityMl) {
      throw const FormatException(
        'Bottle capacity must be at most 5,000 ml.',
      );
    }
    final currentUid = _requireUid();
    _customBottleMl = clean;
    _safeNotify();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('water_bottle_ml_$currentUid', clean);
    } catch (_) {}
  }

  Future<void> saveDailyTargetMl(int targetMl) async {
    final clean = ValueValidators.requirePositiveInt(
      targetMl,
      label: 'Daily water target (ml)',
    );
    if (clean > maxDailyTargetMl) {
      throw const FormatException(
        'Daily water target must be at most 15,000 ml.',
      );
    }
    await _runMutation((uid) async {
      await _waterRepo.saveDailyWaterTargetMl(uid, clean);
      _dailyTargetMl = clean;
    });
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _subs.clear();
    super.dispose();
  }
}

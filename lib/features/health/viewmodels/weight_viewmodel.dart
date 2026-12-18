import 'package:flutter/foundation.dart';

import '../../../core/data/firestore_helpers.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/value_validators.dart';
import '../../guest/models/guest_demo_data.dart';
import '../../guest/repositories/guest_demo_repository.dart';
import '../../profile/repositories/profile_repository.dart';
import '../models/bmi_calculator.dart';
import '../models/weight_record.dart';
import '../repositories/weight_repository.dart';

/// Coordinates Weight Tracking, Height Management, BMI calculations, Progress
/// Analytics, and Guest BMI Preview.
class WeightViewModel extends ChangeNotifier {
  WeightViewModel({
    required WeightRepository weightRepository,
    ProfileRepository? profileRepository,
    GuestDemoRepository? guestDemoRepository,
  }) : _weightRepo = weightRepository,
       _profileRepo = profileRepository,
       _guestDemoRepo = guestDemoRepository ?? AssetGuestDemoRepository() {
    if (_weightRepo is FirestoreWeightRepository) {
      _weightRepo.onAsyncWriteError = (Object e) {
        _lastWritePending = false;
        _errorMessage = RepositoryErrorMapper.map(e).message;
        _safeNotify();
      };
    }
  }

  final WeightRepository _weightRepo;
  final ProfileRepository? _profileRepo;
  final GuestDemoRepository _guestDemoRepo;
  final SubscriptionBag _subs = SubscriptionBag();

  String? _uid;
  bool _isGuest = true;
  double? _profileHeightCm;
  double? _targetWeightKg;
  int? _daysWindow = 30;
  bool _isLoading = false;
  bool _isSaving = false;
  bool _lastWritePending = false;
  bool _disposed = false;
  String? _errorMessage;

  List<WeightRecord> _records = const [];
  GuestDemoData? _guestDemo;

  String? get currentUid => _uid;
  bool get isGuest => _isGuest;
  double? get profileHeightCm => _profileHeightCm;
  double? get targetWeightKg => _targetWeightKg;
  int? get daysWindow => _daysWindow;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  bool get lastWritePending => _lastWritePending;
  String? get errorMessage => _errorMessage;
  List<WeightRecord> get records => _records;
  GuestDemoData? get guestDemo => _guestDemo;

  bool get hasPendingWrites =>
      _records.any((r) => r.syncMetadata?.hasPendingWrites == true);

  bool get hasCachedOnlyData =>
      _records.any((r) => r.syncMetadata?.isFromCache == true);

  WeightProgressSummary get allTimeSummary => WeightProgressCalculator.summarize(
    _records,
    targetWeightKg: _targetWeightKg,
  );

  WeightProgressSummary get windowedSummary =>
      WeightProgressCalculator.summarize(
        _records,
        daysWindow: _daysWindow,
        targetWeightKg: _targetWeightKg,
      );

  WeightRecord? get latestRecord => allTimeSummary.latestRecord;

  BmiResult? get currentBmi => BmiCalculator.calculate(
    weightKg: latestRecord?.weightKg,
    heightCm: _profileHeightCm,
  );

  void setDaysWindow(int? days) {
    if (_daysWindow == days) return;
    _daysWindow = days;
    _safeNotify();
  }

  Future<void> bindSession({
    required String? uid,
    required bool isGuest,
    double? profileHeightCm,
    double? targetWeightKg,
  }) async {
    final sameUser = _uid == uid && _isGuest == isGuest;
    _profileHeightCm = profileHeightCm;
    _targetWeightKg = targetWeightKg;
    if (sameUser && (_records.isNotEmpty || _guestDemo != null)) {
      _safeNotify();
      return;
    }
    await _subs.clear();
    _uid = uid;
    _isGuest = isGuest;
    _records = const [];
    _guestDemo = null;
    _errorMessage = null;
    _lastWritePending = false;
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
        _subs.add(
          _weightRepo
              .watchWeightRecords(currentUid)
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

  Future<void> saveWeightRecord({
    String? existingRecordId,
    required double weightKg,
    required DateTime recordedAt,
    double? heightCmSnapshotOverride,
    String? notes,
  }) async {
    final snapshotHeight = heightCmSnapshotOverride ?? _profileHeightCm;
    if (snapshotHeight == null || snapshotHeight <= 0) {
      throw const FormatException(
        'Please set your height (cm) before saving a weight record.',
      );
    }
    final id = existingRecordId ?? FirestoreUserScope.generateStableId('w');
    final model = WeightRecord.validated(
      recordId: id,
      weightKg: weightKg,
      heightCmSnapshot: snapshotHeight,
      recordedAt: recordedAt,
      recordDate: FitPulseDateTime.formatLocalDate(recordedAt),
      notes: notes,
    );
    await _runMutation((uid) async {
      if (existingRecordId == null) {
        await _weightRepo.createWeightRecord(uid, model);
      } else {
        await _weightRepo.updateWeightRecord(uid, model);
      }
    });
  }

  Future<void> deleteWeightRecord(String recordId) =>
      _runMutation((uid) => _weightRepo.deleteWeightRecord(uid, recordId));

  Future<void> updateHeightCm(
    double heightCm, {
    Future<void> Function(double heightCm)? onUpdateSessionHeight,
  }) async {
    final clean = ValueValidators.requirePositiveFinite(
      heightCm,
      label: 'Height (cm)',
    );
    if (clean > WeightRecord.maxHeightCm) {
      throw const FormatException('Height (cm) must be at most 300 cm.');
    }
    await _runMutation((uid) async {
      if (onUpdateSessionHeight != null) {
        await onUpdateSessionHeight(clean);
      } else if (_profileRepo != null) {
        await _profileRepo.updateHeightCm(uid, clean);
      }
      _profileHeightCm = clean;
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

import 'package:flutter/material.dart';

import '../../../core/data/firestore_helpers.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../analytics/models/analytics_models.dart';
import '../models/app_settings.dart';
import '../repositories/settings_repository.dart';

/// ViewModel managing M08.2 Application Settings, account-scoped Firestore
/// persistence, local Guest preferences, and display formatting helpers.
class SettingsViewModel extends ChangeNotifier {
  SettingsViewModel({required SettingsRepository settingsRepository})
    : _repo = settingsRepository {
    if (_repo is FirestoreSettingsRepository) {
      _repo.onAsyncWriteError = _handleAsyncWriteError;
    }
  }

  final SettingsRepository _repo;
  final SubscriptionBag _subs = SubscriptionBag();

  bool _isGuest = false;
  String? _uid;
  int _sessionEpoch = 0;

  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;
  String? _syncMessage;
  AppSettings _settings = const AppSettings();

  bool get isGuest => _isGuest;
  String? get uid => _uid;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;
  String? get syncMessage => _syncMessage;
  AppSettings get settings => _settings;

  bool get hasPendingWrites => !_isGuest && _settings.hasPendingWrites;
  bool get isFromCache => !_isGuest && _settings.isFromCache;

  AnalyticsPeriod get defaultAnalyticsPeriodEnum {
    switch (_settings.defaultAnalyticsPeriod) {
      case '30d':
        return AnalyticsPeriod.days30;
      case '90d':
        return AnalyticsPeriod.days90;
      default:
        return AnalyticsPeriod.days7;
    }
  }

  /// Formats an ISO `YYYY-MM-DD` date string according to `settings.dateFormat`.
  String formatIsoDate(String isoDate) {
    final parsed = FitPulseDateTime.tryParseLocalDate(isoDate);
    if (parsed == null) return isoDate;
    if (_settings.dateFormat == 'dd/MM/yyyy') {
      final d = parsed.day.toString().padLeft(2, '0');
      final m = parsed.month.toString().padLeft(2, '0');
      final y = parsed.year.toString().padLeft(4, '0');
      return '$d/$m/$y';
    }
    return isoDate;
  }

  /// Formats a [DateTime] clock time according to `settings.timeFormat`.
  String formatTime(DateTime dt) {
    final l = dt.toLocal();
    final mm = l.minute.toString().padLeft(2, '0');
    if (_settings.timeFormat == '12h') {
      final period = l.hour >= 12 ? 'PM' : 'AM';
      final h12 = l.hour % 12 == 0 ? 12 : l.hour % 12;
      return '$h12:$mm $period';
    }
    final hh = l.hour.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  void clearSyncMessage() {
    _syncMessage = null;
    notifyListeners();
  }

  void _handleAsyncWriteError(Object error) {
    _syncMessage = 'Pending settings change failed to sync: $error';
    notifyListeners();
  }

  Future<void> bindSession({required bool isGuest, required String? uid}) async {
    if (_isGuest == isGuest && _uid == uid) return;
    _sessionEpoch++;
    _subs.clear();
    _isGuest = isGuest;
    _uid = uid;
    _errorMessage = null;
    _syncMessage = null;
    _settings = const AppSettings();
    notifyListeners();
    await load();
  }

  Future<void> load() async {
    final epoch = _sessionEpoch;
    final boundUid = _uid;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final local = await _repo.loadLocalPreferences();
    if (epoch != _sessionEpoch) return;
    _settings = local;

    if (_isGuest || boundUid == null || boundUid.isEmpty) {
      _isLoading = false;
      notifyListeners();
      return;
    }

    _subs.clear();
    _subs.add(
      _repo.watchUserSettings(boundUid).listen(
        (remote) {
          if (epoch != _sessionEpoch || _uid != boundUid) return;
          if (remote != null) {
            _settings = remote;
          }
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
  }

  Future<bool> updateSettings(AppSettings next) async {
    final epoch = _sessionEpoch;
    final boundUid = _uid;
    _settings = next;
    _errorMessage = null;
    notifyListeners();

    await _repo.saveLocalPreferences(next);
    if (_isGuest || boundUid == null || boundUid.isEmpty) {
      return true;
    }

    _isSaving = true;
    notifyListeners();
    try {
      await _repo.saveUserSettings(boundUid, next);
      return true;
    } catch (e) {
      if (epoch == _sessionEpoch) _errorMessage = e.toString();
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

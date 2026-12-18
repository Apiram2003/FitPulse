import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/data/firestore_helpers.dart';
import '../models/app_settings.dart';

/// Repository contract for M08.2 Application Settings (`users/{uid}/settings/preferences`
/// + device-local non-personal preferences).
abstract class SettingsRepository {
  Stream<AppSettings?> watchUserSettings(String uid);
  Future<void> saveUserSettings(String uid, AppSettings settings);
  Future<AppSettings> loadLocalPreferences();
  Future<void> saveLocalPreferences(AppSettings settings);
}

class FirestoreSettingsRepository implements SettingsRepository {
  FirestoreSettingsRepository({FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  static const Duration _offlineFallbackTimeout = Duration(seconds: 2);
  static const String _kDateFormat = 'fitpulse_date_format';
  static const String _kTimeFormat = 'fitpulse_time_format';
  static const String _kFirstDay = 'fitpulse_first_day_of_week';
  static const String _kAnalyticsPeriod = 'fitpulse_default_analytics_period';

  final FirebaseFirestore? _firestoreOverride;
  bool get _hasFirestore =>
      _firestoreOverride != null || Firebase.apps.isNotEmpty;
  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  void Function(Object error)? onAsyncWriteError;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      FirestoreUserScope.userSubcollection(_firestore, uid, 'settings')
          .doc('preferences');

  Future<bool> _awaitWrite(Future<void> write) async {
    var timedOut = false;
    await write.timeout(
      _offlineFallbackTimeout,
      onTimeout: () {
        timedOut = true;
      },
    );
    if (timedOut) {
      unawaited(
        write.then<void>(
          (_) {},
          onError: (Object e, StackTrace _) {
            onAsyncWriteError?.call(RepositoryErrorMapper.map(e));
          },
        ),
      );
      return false;
    }
    return true;
  }

  @override
  Stream<AppSettings?> watchUserSettings(String uid) {
    if (!_hasFirestore) return Stream.value(null);
    return _doc(uid).snapshots(includeMetadataChanges: true).map((snap) {
      if (!snap.exists) return null;
      return AppSettings.fromFirestore(snap);
    });
  }

  @override
  Future<void> saveUserSettings(String uid, AppSettings settings) async {
    try {
      await _awaitWrite(_doc(uid).set(settings.toFirestoreMap()));
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }

  @override
  Future<AppSettings> loadLocalPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final df = prefs.getString(_kDateFormat);
      final tf = prefs.getString(_kTimeFormat);
      final fd = prefs.getString(_kFirstDay);
      final ap = prefs.getString(_kAnalyticsPeriod);
      return AppSettings(
        dateFormat: AppSettings.allowedDateFormats.contains(df)
            ? df!
            : 'yyyy-MM-dd',
        timeFormat: AppSettings.allowedTimeFormats.contains(tf) ? tf! : '24h',
        firstDayOfWeek: AppSettings.allowedFirstDays.contains(fd)
            ? fd!
            : 'monday',
        defaultAnalyticsPeriod:
            AppSettings.allowedAnalyticsPeriods.contains(ap) ? ap! : '7d',
      );
    } catch (_) {
      return const AppSettings();
    }
  }

  @override
  Future<void> saveLocalPreferences(AppSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kDateFormat, settings.dateFormat);
      await prefs.setString(_kTimeFormat, settings.timeFormat);
      await prefs.setString(_kFirstDay, settings.firstDayOfWeek);
      await prefs.setString(_kAnalyticsPeriod, settings.defaultAnalyticsPeriod);
    } catch (_) {}
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';

enum FirebaseStatus { initialising, initialised, failed }

class FirebaseInitialisationService extends ChangeNotifier {
  FirebaseInitialisationService({Future<void> Function()? initialise})
    : _initialise = initialise ?? _startFirebase;

  final Future<void> Function() _initialise;
  FirebaseStatus _status = FirebaseStatus.initialising;
  FirebaseStatus get status => _status;
  bool _running = false;

  static const bool _useEmulator =
      kDebugMode && bool.fromEnvironment('USE_FIREBASE_EMULATOR');
  static const String _emulatorHost = String.fromEnvironment(
    'FIREBASE_EMULATOR_HOST',
    defaultValue: '10.0.2.2',
  );

  static Future<void> _startFirebase() async {
    final options = DefaultFirebaseOptions.currentPlatform;
    final app = await Firebase.initializeApp(options: options);
    if (app.options.projectId != options.projectId ||
        app.options.appId != options.appId) {
      throw StateError('Unexpected Firebase configuration');
    }
    if (_useEmulator) {
      await FirebaseAuth.instance.useAuthEmulator(_emulatorHost, 9099);
      FirebaseFirestore.instance.useFirestoreEmulator(_emulatorHost, 8080);
      debugPrint(
        'FitPulse EMULATOR mode active ($_emulatorHost:9099 / 8080)',
      );
      return;
    }
    if (kDebugMode) {
      debugPrint(
        'FitPulse SDK ready: ${app.options.projectId} ${app.options.appId}',
      );
    }
  }

  Future<void> start() async {
    if (_running || _status == FirebaseStatus.initialised) return;
    _running = true;
    _status = FirebaseStatus.initialising;
    notifyListeners();
    try {
      await _initialise();
      _status = FirebaseStatus.initialised;
    } catch (_) {
      _status = FirebaseStatus.failed;
    } finally {
      _running = false;
      notifyListeners();
    }
  }
}

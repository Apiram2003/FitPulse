import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Represents local network interface availability.
///
/// Note: [interfaceAvailable] only means a device network interface (Wi-Fi,
/// mobile data, or ethernet) is active—it does NOT prove Firebase is reachable.
enum NetworkInterfaceState {
  unknown('Status unknown'),
  offline('Offline (no network)'),
  interfaceAvailable('Network available (reachability unconfirmed)');

  const NetworkInterfaceState(this.label);
  final String label;
}

/// Abstract connectivity service for production and deterministic testing.
abstract class ConnectivityService extends ChangeNotifier {
  NetworkInterfaceState get state;
  bool get hasNetworkInterface =>
      state == NetworkInterfaceState.interfaceAvailable;
  bool get isOffline => state == NetworkInterfaceState.offline;

  Future<void> initialize();
  Future<NetworkInterfaceState> checkNow();
}

class ConnectivityPlusService extends ConnectivityService {
  ConnectivityPlusService({Connectivity? connectivity})
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;
  StreamSubscription<List<ConnectivityResult>>? _sub;
  NetworkInterfaceState _state = NetworkInterfaceState.unknown;
  bool _initialized = false;

  @override
  NetworkInterfaceState get state => _state;

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    final initial = await checkNow();
    if (initial == NetworkInterfaceState.unknown) {
      // Platform plugin is unavailable in headless/widget tests.
      return;
    }
    try {
      _sub = _connectivity.onConnectivityChanged.listen(
        _updateFromResults,
        onError: (_) {},
      );
    } catch (_) {
      // Headless/widget test environment without connectivity plugin.
    }
  }

  @override
  Future<NetworkInterfaceState> checkNow() async {
    try {
      final results = await _connectivity.checkConnectivity();
      _updateFromResults(results);
    } catch (_) {
      // Leave unknown if platform channel is unavailable.
    }
    return _state;
  }

  void _updateFromResults(List<ConnectivityResult> results) {
    final hasNet = results.any((r) => r != ConnectivityResult.none);
    final next = hasNet
        ? NetworkInterfaceState.interfaceAvailable
        : NetworkInterfaceState.offline;
    if (_state != next) {
      _state = next;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// Deterministic in-memory [ConnectivityService] for unit & widget tests.
class FakeConnectivityService extends ConnectivityService {
  FakeConnectivityService({
    NetworkInterfaceState initialState =
        NetworkInterfaceState.interfaceAvailable,
  }) : _state = initialState;

  NetworkInterfaceState _state;

  @override
  NetworkInterfaceState get state => _state;

  void setState(NetworkInterfaceState next) {
    if (_state != next) {
      _state = next;
      notifyListeners();
    }
  }

  @override
  Future<void> initialize() async {}

  @override
  Future<NetworkInterfaceState> checkNow() async => _state;
}

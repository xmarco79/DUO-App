import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Tracks the device's network interface state.
///
/// A Wi-Fi/mobile connection does not guarantee Internet access, so every
/// repository operation must still handle timeouts and network exceptions.
class OursOfflineService {
  OursOfflineService._();

  static final Connectivity _connectivity = Connectivity();
  static final ValueNotifier<bool> hasNetworkInterface = ValueNotifier<bool>(true);
  static StreamSubscription<List<ConnectivityResult>>? _subscription;
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final current = await _connectivity
          .checkConnectivity()
          .timeout(const Duration(seconds: 3));
      _apply(current);
      _subscription = _connectivity.onConnectivityChanged.listen(
        _apply,
        onError: (_) {},
      );
    } catch (_) {
      // Do not falsely force the app into offline mode if the platform
      // connectivity plugin is temporarily unavailable.
      hasNetworkInterface.value = true;
    }
  }

  static void _apply(List<ConnectivityResult> results) {
    hasNetworkInterface.value =
        results.any((result) => result != ConnectivityResult.none);
  }

  static Future<void> refresh() async {
    try {
      _apply(await _connectivity.checkConnectivity());
    } catch (_) {}
  }

  static Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
    _initialized = false;
  }
}

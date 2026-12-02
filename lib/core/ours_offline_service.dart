import 'dart:async';
import 'dart:io';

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
  static int _probeGeneration = 0;

  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final current = await _connectivity
          .checkConnectivity()
          .timeout(const Duration(seconds: 3));
      await _apply(current);
      _subscription = _connectivity.onConnectivityChanged.listen(
        (results) => unawaited(_apply(results)),
        onError: (_) {},
      );
    } catch (_) {
      // Do not falsely force the app into offline mode if the platform
      // connectivity plugin is temporarily unavailable.
      hasNetworkInterface.value = true;
    }
  }

  static Future<void> _apply(List<ConnectivityResult> results) async {
    final generation = ++_probeGeneration;
    final hasInterface =
        results.any((result) => result != ConnectivityResult.none);
    if (!hasInterface) {
      hasNetworkInterface.value = false;
      return;
    }

    // Connectivity type alone is not proof of Internet access (for example,
    // Wi-Fi may be connected to a captive portal). A short TCP probe checks
    // whether a public HTTPS endpoint is reachable without depending on OURS.
    Socket? socket;
    try {
      socket = await Socket.connect(
        '1.1.1.1',
        443,
        timeout: const Duration(seconds: 2),
      );
      if (generation == _probeGeneration) {
        hasNetworkInterface.value = true;
      }
    } catch (_) {
      if (generation == _probeGeneration) {
        hasNetworkInterface.value = false;
      }
    } finally {
      socket?.destroy();
    }
  }

  static Future<void> refresh() async {
    try {
      await _apply(await _connectivity.checkConnectivity());
    } catch (_) {}
  }

  static Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
    _initialized = false;
  }
}

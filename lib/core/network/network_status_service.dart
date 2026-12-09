import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:dream_community_app/core/config/api_config.dart';

/// Singleton service that tracks connectivity state to the Laravel MySQL API.
/// Uses a 2-failure debounce and 8s recovery timeout so brief GoDaddy shared-hosting
/// hiccups never flash a false "Reconnecting to server..." banner.
class NetworkStatusService {
  NetworkStatusService._();
  static final NetworkStatusService instance = NetworkStatusService._();

  static const int _offlineThreshold = 2;

  final ValueNotifier<bool> isOnlineNotifier = ValueNotifier<bool>(true);
  bool _wasOffline = false;
  int _consecutiveFailures = 0;
  Timer? _recoveryTimer;

  bool get isOnline => isOnlineNotifier.value;
  bool get wasOffline => _wasOffline;

  /// Debounced failure reporter for Dio interceptors (requires 2 consecutive failures).
  void reportConnectionFailure() {
    _consecutiveFailures++;
    if (_consecutiveFailures >= _offlineThreshold) {
      setOffline();
    }
  }

  void setOffline() {
    if (isOnlineNotifier.value) {
      isOnlineNotifier.value = false;
      _wasOffline = true;
      _startRecoveryCheck();
    }
  }

  void setOnline() {
    _consecutiveFailures = 0;
    _recoveryTimer?.cancel();
    if (!isOnlineNotifier.value) {
      isOnlineNotifier.value = true;
    }
  }

  void _startRecoveryCheck() {
    _recoveryTimer?.cancel();
    _recoveryTimer = Timer.periodic(const Duration(seconds: 10), (timer) async {
      final success = await checkConnection();
      if (success) {
        timer.cancel();
        setOnline();
      }
    });
  }

  Future<bool> checkConnection() async {
    try {
      final uri = Uri.parse(ApiConfig.baseUrl);
      final res = await http.get(uri).timeout(const Duration(seconds: 8));
      return res.statusCode < 500;
    } catch (_) {
      return false;
    }
  }
}

import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../auth_service.dart';

/// Memantau koneksi perangkat sekaligus memastikan server SIATAB benar-benar
/// dapat dijangkau. `connectivity_plus` saja tidak cukup karena WiFi bisa
/// tersambung tanpa akses internet.
class NetworkStatusService extends ChangeNotifier {
  NetworkStatusService({http.Client? client})
    : _client = client ?? http.Client() {
    _init();
  }

  static const _probeTimeout = Duration(seconds: 6);

  final http.Client _client;
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  bool _isOnline = true;
  bool _isChecking = false;
  bool _initialized = false;

  bool get isOnline => _isOnline;
  bool get isChecking => _isChecking;
  bool get isInitialized => _initialized;

  Future<void> _init() async {
    try {
      _applyConnectivity(await Connectivity().checkConnectivity());
      _subscription = Connectivity().onConnectivityChanged.listen(
        _applyConnectivity,
      );
    } catch (_) {
      // Plugin tidak tersedia (mis. di test) - anggap online sampai probe
      // pertama memberi hasil.
    }
    await refresh();
  }

  void _applyConnectivity(List<ConnectivityResult> results) {
    final hasInterface = results.any((r) => r != ConnectivityResult.none);
    if (!hasInterface) {
      _setOnline(false);
    } else {
      // Ada interface; tetap perlu probe untuk memastikan internet benar ada.
      unawaited(refresh());
    }
  }

  /// Memeriksa ulang koneksi ke server. Hasil disimpan di [isOnline].
  Future<bool> refresh() async {
    if (_isChecking) return _isOnline;
    _isChecking = true;
    notifyListeners();

    var online = false;
    try {
      final results = await Connectivity().checkConnectivity();
      final hasInterface = results.any((r) => r != ConnectivityResult.none);
      online = hasInterface && await _probeServer();
    } catch (_) {
      online = false;
    }

    _isChecking = false;
    _setOnline(online);
    notifyListeners();
    return _isOnline;
  }

  /// Cek cepat tanpa mengubah state, dipakai repository sebelum fetch.
  Future<bool> checkNow() async {
    try {
      final results = await Connectivity().checkConnectivity();
      if (!results.any((r) => r != ConnectivityResult.none)) {
        _setOnline(false);
        return false;
      }
      final online = await _probeServer();
      _setOnline(online);
      return online;
    } catch (_) {
      _setOnline(false);
      return false;
    }
  }

  Future<bool> _probeServer() async {
    try {
      final response = await _client
          .get(Uri.parse('${AuthService.baseUrl}/api/public/session-token'))
          .timeout(_probeTimeout);
      // Respons HTTP apa pun berarti server/jaringan dapat dijangkau.
      return response.statusCode > 0;
    } on SocketException {
      return false;
    } on TimeoutException {
      return false;
    } catch (_) {
      return false;
    }
  }

  void markOffline() => _setOnline(false);

  void markOnline() => _setOnline(true);

  void _setOnline(bool value) {
    final changed = _isOnline != value;
    _isOnline = value;
    _initialized = true;
    if (changed) notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _client.close();
    super.dispose();
  }
}

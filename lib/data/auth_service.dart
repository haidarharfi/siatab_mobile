import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AuthService extends ChangeNotifier {
  static const baseUrl = 'https://siatab.sda.pu.go.id';
  static const _tokenKey = 'siatab_access_token';
  static const _expiryKey = 'siatab_token_expiry';

  String? _token;
  DateTime? _expiry;
  bool _initialized = false;

  /// Mode demo operator: masuk tanpa API (in-memory, tidak disimpan).
  bool _isPreviewOperator = false;

  bool get isInitialized => _initialized;
  bool get isLoggedIn => _token != null || _isPreviewOperator;
  bool get isPreviewOperator => _isPreviewOperator;
  String? get token => _token;

  Future<void> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final storedToken = prefs.getString(_tokenKey);
    final storedExpiry = prefs.getString(_expiryKey);

    if (storedToken != null && storedExpiry != null) {
      final expiry = DateTime.tryParse(storedExpiry);
      if (expiry != null && expiry.isAfter(DateTime.now())) {
        _token = storedToken;
        _expiry = expiry;
      } else {
        await prefs.remove(_tokenKey);
        await prefs.remove(_expiryKey);
      }
    }

    _initialized = true;
    notifyListeners();
  }

  Future<String?> login(String username, String password) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/login/'),
            body: {'username': username, 'password': password},
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 429) {
        return 'Terlalu banyak percobaan login. Coba lagi beberapa saat lagi.';
      }
      if (response.statusCode != 200) {
        return 'Login gagal. Periksa kembali username dan password.';
      }

      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final accessToken = body['access_token'] as String?;
      final expiresAt = body['expires_at'] as String?;

      if (accessToken == null) {
        return 'Respons server tidak valid.';
      }

      _token = accessToken;
      _expiry = expiresAt != null ? DateTime.tryParse(expiresAt) : null;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, accessToken);
      if (_expiry != null) {
        await prefs.setString(_expiryKey, _expiry!.toIso8601String());
      }

      notifyListeners();
      return null;
    } on TimeoutException {
      return 'Koneksi ke server timeout. Periksa jaringan Anda.';
    } on SocketException {
      return 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.';
    } catch (_) {
      return 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.';
    }
  }

  /// Masuk sebagai operator demo: tanpa API, tanpa persistensi.
  /// Sesi hilang saat aplikasi di-restart.
  void enterOperatorPreview() {
    _isPreviewOperator = true;
    notifyListeners();
  }

  Future<void> logout() async {
    _token = null;
    _expiry = null;
    _isPreviewOperator = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_expiryKey);
    notifyListeners();
  }
}

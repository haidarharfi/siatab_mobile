import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'auth_service.dart';

/// Manages the short-lived public token required by the `/map/*` thematic
/// layer endpoints. This is a separate auth mechanism from [AuthService]'s
/// JWT bearer token (see `GET /api/public/session-token`).
class PublicMapTokenService {
  String? _token;
  DateTime? _expiry;
  Future<String?>? _inFlight;

  Future<String?> getToken() async {
    if (_token != null &&
        _expiry != null &&
        _expiry!.isAfter(DateTime.now().add(const Duration(seconds: 20)))) {
      return _token;
    }
    return _inFlight ??= _fetchToken().whenComplete(() => _inFlight = null);
  }

  void invalidate() {
    _token = null;
    _expiry = null;
  }

  Future<String?> _fetchToken() async {
    try {
      final response = await http
          .get(Uri.parse('${AuthService.baseUrl}/api/public/session-token'))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) return null;

      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>?;
      final token = data?['token'] as String?;
      final expiresAt = data?['expires_at'];

      if (token == null) return null;

      _token = token;
      _expiry = expiresAt is num
          ? DateTime.fromMillisecondsSinceEpoch(expiresAt.toInt() * 1000)
          : DateTime.now().add(const Duration(minutes: 9));

      return token;
    } catch (_) {
      return null;
    }
  }
}

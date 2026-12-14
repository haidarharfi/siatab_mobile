import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'auth_service.dart';
import 'public_map_token_service.dart';

class MapThemeException implements Exception {
  MapThemeException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Fetches thematic map boundary layers (CAT, wilayah administrasi, dst)
/// from the `/map/*` endpoints. These are public but token-gated (see
/// [PublicMapTokenService]) and always require a `bbox` so the server only
/// returns features intersecting the current viewport - full-file requests
/// (no bbox) can be tens of MB.
class MapThemeApiClient {
  MapThemeApiClient(this._tokenService);

  final PublicMapTokenService _tokenService;

  Future<Map<String, dynamic>> fetchGeoJson(
    String path, {
    required List<double> bbox,
  }) {
    final bboxParam = bbox.map((v) => v.toStringAsFixed(6)).join(',');
    return _request(path, bboxParam);
  }

  Future<Map<String, dynamic>> _request(
    String path,
    String bboxParam, {
    bool retrying = false,
  }) async {
    final token = await _tokenService.getToken();
    if (token == null) {
      throw MapThemeException('Tidak dapat mengambil token akses peta.');
    }

    final uri = Uri.parse(
      '${AuthService.baseUrl}$path',
    ).replace(queryParameters: {'bbox': bboxParam});

    final http.Response response;
    try {
      response = await http
          .get(uri, headers: {'X-Public-Token': token})
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw MapThemeException('Koneksi timeout saat memuat layer peta.');
    } on SocketException {
      throw MapThemeException('Tidak dapat terhubung ke server.');
    } catch (_) {
      throw MapThemeException('Terjadi kesalahan saat memuat layer peta.');
    }

    if (response.statusCode == 401 && !retrying) {
      _tokenService.invalidate();
      return _request(path, bboxParam, retrying: true);
    }
    if (response.statusCode != 200) {
      throw MapThemeException(
        'Gagal memuat layer peta (${response.statusCode}).',
      );
    }

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw MapThemeException('Format respons layer peta tidak dikenal.');
      }
      return decoded;
    } on MapThemeException {
      rethrow;
    } catch (_) {
      throw MapThemeException('Format respons layer peta tidak dikenal.');
    }
  }
}

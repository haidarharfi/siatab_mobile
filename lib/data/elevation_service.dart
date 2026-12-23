import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class ElevationException implements Exception {
  ElevationException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Mengambil elevasi tanah dari koordinat via layanan gratis tanpa API key.
/// Penyedia utama Open-Meteo; Open-Elevation dipakai sebagai cadangan.
class ElevationService {
  ElevationService({this.httpClient});

  final http.Client? httpClient;

  static const _timeout = Duration(seconds: 10);

  Future<double> fetchElevation(LatLng point) async {
    final failures = <String>[];
    try {
      return await _fetchOpenMeteo(point);
    } on ElevationException catch (error) {
      failures.add(error.message);
    }
    try {
      return await _fetchOpenElevation(point);
    } on ElevationException catch (error) {
      failures.add(error.message);
    }
    throw ElevationException(
      'Gagal mengambil data elevasi. ${failures.join(' ')}',
    );
  }

  Future<http.Response> _get(Uri uri) {
    final client = httpClient;
    if (client != null) return client.get(uri);
    final owned = http.Client();
    return owned.get(uri).whenComplete(owned.close);
  }

  Future<double> _fetchOpenMeteo(LatLng point) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/elevation', {
      'latitude': '${point.latitude}',
      'longitude': '${point.longitude}',
    });
    final response = await _request(uri, 'Open-Meteo');
    if (response.statusCode != 200) {
      throw ElevationException(
        'Open-Meteo membalas HTTP ${response.statusCode}.',
      );
    }
    try {
      final decoded = jsonDecode(response.body);
      final values = decoded is Map ? decoded['elevation'] : null;
      if (values is List && values.isNotEmpty && values.first is num) {
        return (values.first as num).toDouble();
      }
    } catch (_) {
      // Ditangani sebagai format tidak dikenal di bawah.
    }
    throw ElevationException('Format data Open-Meteo tidak dikenal.');
  }

  Future<double> _fetchOpenElevation(LatLng point) async {
    final uri = Uri.parse('https://api.open-elevation.com/api/v1/lookup')
        .replace(
          queryParameters: {
            'locations': '${point.latitude},${point.longitude}',
          },
        );
    final response = await _request(uri, 'Open-Elevation');
    if (response.statusCode != 200) {
      throw ElevationException(
        'Open-Elevation membalas HTTP ${response.statusCode}.',
      );
    }
    try {
      final decoded = jsonDecode(response.body);
      final results = decoded is Map ? decoded['results'] : null;
      if (results is List && results.isNotEmpty) {
        final first = results.first;
        final elevation = first is Map ? first['elevation'] : null;
        if (elevation is num) return elevation.toDouble();
      }
    } catch (_) {
      // Ditangani sebagai format tidak dikenal di bawah.
    }
    throw ElevationException('Format data Open-Elevation tidak dikenal.');
  }

  Future<http.Response> _request(Uri uri, String provider) async {
    try {
      return await _get(uri).timeout(_timeout);
    } on TimeoutException {
      throw ElevationException('$provider timeout.');
    } on ElevationException {
      rethrow;
    } catch (_) {
      throw ElevationException('$provider tidak dapat dihubungi.');
    }
  }
}

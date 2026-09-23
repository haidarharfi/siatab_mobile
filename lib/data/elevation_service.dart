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

/// Looks up ground elevation for a coordinate via the free, keyless
/// Open-Elevation API (SRTM-based, ~30m resolution).
class ElevationService {
  Future<double> fetchElevation(LatLng point) async {
    final uri = Uri.parse('https://api.open-elevation.com/api/v1/lookup')
        .replace(
          queryParameters: {
            'locations': '${point.latitude},${point.longitude}',
          },
        );

    final http.Response response;
    try {
      response = await http.get(uri).timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw ElevationException('Koneksi timeout saat mengambil data elevasi.');
    } catch (_) {
      throw ElevationException('Tidak dapat terhubung ke layanan elevasi.');
    }

    if (response.statusCode != 200) {
      throw ElevationException(
        'Gagal mengambil data elevasi (${response.statusCode}).',
      );
    }

    final decoded = jsonDecode(response.body);
    final results = decoded is Map ? decoded['results'] : null;
    if (results is! List || results.isEmpty) {
      throw ElevationException('Data elevasi tidak ditemukan.');
    }
    final elevation = (results.first as Map)['elevation'];
    if (elevation is! num) {
      throw ElevationException('Format data elevasi tidak dikenal.');
    }
    return elevation.toDouble();
  }
}

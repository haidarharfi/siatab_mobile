import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show compute, debugPrint;
import 'package:http/http.dart' as http;

import '../models/gems.dart';
import 'auth_service.dart';
import 'public_map_token_service.dart';

dynamic _decodeGemsJsonIsolate(String raw) => jsonDecode(raw);

/// Parse respons endpoint koordinat menjadi baris minimal agar payload besar
/// (beberapa MB) tidak perlu ditahan utuh di isolate utama.
Map<String, dynamic> _parseCoordinateRowsIsolate(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      return const {'error': 'Format respons GeMS tidak dikenal.'};
    }
    if (decoded['success'] == false) {
      final message = decoded['message'];
      return {
        'error': message is String && message.isNotEmpty
            ? message
            : 'Gagal memuat data GeMS.',
      };
    }
    final rows = decoded['data'];
    if (rows is! List) return const {'rows': <Map<String, dynamic>>[]};
    final result = <Map<String, dynamic>>[];
    for (final row in rows) {
      if (row is! Map) continue;
      final kode = parseGemsString(row['kode_integrasi']);
      if (kode == null) continue;
      result.add({
        'kode_integrasi': kode,
        'latitude': row['latitude'] ?? row['lat'],
        'longitude': row['longitude'] ?? row['lng'],
        'nama': row['nama'] ?? row['nama_sumur'],
        'nama_sumur': row['nama_sumur'],
        'jenis': row['jenis'],
        'jenis_sumur': row['jenis_sumur'],
        'nm_balai': row['nm_balai'],
      });
    }
    return {'rows': result};
  } catch (_) {
    return const {'error': 'Format respons GeMS tidak dikenal.'};
  }
}

class GemsApiException implements Exception {
  GemsApiException(this.message, {this.statusCode, this.retryAfter});

  final String message;

  /// Kode HTTP dari server (mis. 429 = terlalu banyak permintaan).
  final int? statusCode;

  /// Saran jeda dari header `Retry-After` (untuk 429).
  final Duration? retryAfter;

  bool get isRateLimited => statusCode == 429;

  @override
  String toString() => message;
}

/// Klien data GeMS publik. Endpoint peta dan landing GeMS memakai
/// `X-Public-Token`, sedangkan detail perangkat/readings dapat diakses
/// dengan token publik yang sama.
class GemsApiClient {
  GemsApiClient(this._tokenService);

  final PublicMapTokenService _tokenService;

  GemsSnapshot? _snapshot;
  Future<GemsSnapshot>? _snapshotInFlight;

  Future<GemsSnapshot> fetchSnapshot({bool force = false}) {
    if (!force && _snapshot != null) {
      return Future.value(_snapshot!);
    }
    final existing = _snapshotInFlight;
    if (existing != null) return existing;

    final future = _loadSnapshot().whenComplete(() => _snapshotInFlight = null);
    _snapshotInFlight = future;
    return future;
  }

  Future<GemsSnapshot> _loadSnapshot() async {
    final gemsBody = await _getJson('/api/v2/public/landing/gems');
    final gemsData = _dataOf(gemsBody);
    if (gemsData is! List) {
      throw GemsApiException('Format data GeMS tidak dikenal.');
    }

    var mapRows = <Map<String, dynamic>>[];
    try {
      // Endpoint koordinat bisa berukuran beberapa MB. Ambil body mentah lalu
      // parsing + penyaringan kolom dilakukan di isolate terpisah, satu per
      // satu agar puncak pemakaian memori tetap rendah.
      for (final path in const [
        '/api/v2/public/map/sumur-jiat',
        '/api/v2/public/map/sumur-air-baku',
      ]) {
        final body = await _getBody(path);
        final parsed = await compute(_parseCoordinateRowsIsolate, body);
        final error = parsed['error'];
        if (error is String) throw GemsApiException(error);
        final rows = parsed['rows'];
        if (rows is List) {
          mapRows.addAll(rows.whereType<Map<String, dynamic>>());
        }
      }
    } on GemsApiException catch (error) {
      debugPrint('Gagal memuat koordinat GeMS: ${error.message}');
      mapRows = const [];
    } catch (error) {
      debugPrint('Gagal memuat koordinat GeMS: $error');
      mapRows = const [];
    }

    final coordinates = <String, Map<String, dynamic>>{};
    for (final row in mapRows) {
      final kode = parseGemsString(row['kode_integrasi']);
      if (kode != null) coordinates.putIfAbsent(kode, () => row);
    }

    final meta = gemsBody['meta'];
    final metaMap = meta is Map<String, dynamic>
        ? meta
        : const <String, dynamic>{};
    final liveStatus = metaMap['gems_live_status'];
    final liveStatusMap = liveStatus is Map<String, dynamic>
        ? liveStatus
        : const <String, dynamic>{};
    final allBalai =
        (metaMap['all_balai'] as List?)
            ?.map(parseGemsString)
            .whereType<String>()
            .toList() ??
        <String>[];
    final referenceTime =
        parseGemsDate(metaMap['timestamp'])?.toLocal() ?? DateTime.now();

    final wells = <GemsWell>[];
    for (final raw in gemsData.whereType<Map<String, dynamic>>()) {
      final kode = parseGemsString(raw['kode_integrasi']);
      if (kode == null) continue;

      final coordinatesForWell = coordinates[kode];
      final latitude = parseGemsDouble(
        coordinatesForWell?['latitude'] ?? coordinatesForWell?['lat'],
      );
      final longitude = parseGemsDouble(
        coordinatesForWell?['longitude'] ?? coordinatesForWell?['lng'],
      );
      final live = liveStatusMap[kode];
      final liveMap = live is Map<String, dynamic>
          ? live
          : const <String, dynamic>{};
      final awlr = raw['awlr'];
      final awlrMap = awlr is Map<String, dynamic>
          ? awlr
          : const <String, dynamic>{};
      final flow = raw['flow_meter'];
      final flowMap = flow is Map<String, dynamic>
          ? flow
          : const <String, dynamic>{};
      final waterQuality = raw['water_quality'];
      final waterQualityMap = waterQuality is Map<String, dynamic>
          ? waterQuality
          : const <String, dynamic>{};

      final wqValues = <String, double?>{};
      for (final field in GemsReadingPoint.waterQualityFields.keys) {
        if (waterQualityMap.containsKey(field)) {
          wqValues[field] = parseGemsDouble(waterQualityMap[field]);
        }
      }

      wells.add(
        GemsWell(
          kodeIntegrasi: kode,
          name:
              parseGemsString(raw['name']) ??
              parseGemsString(coordinatesForWell?['nama']) ??
              parseGemsString(coordinatesForWell?['nama_sumur']) ??
              kode,
          balai:
              parseGemsString(raw['pj']) ??
              parseGemsString(coordinatesForWell?['nm_balai']),
          latitude: latitude,
          longitude: longitude,
          sumurType:
              parseGemsString(coordinatesForWell?['jenis']) ??
              parseGemsString(coordinatesForWell?['jenis_sumur']),
          hasAglr: raw['has_awlr'] == true || awlrMap.isNotEmpty,
          hasFlowMeter: raw['has_flow_meter'] == true || flowMap.isNotEmpty,
          hasWaterQuality:
              raw['has_water_quality'] == true || waterQualityMap.isNotEmpty,
          aglrStatus: parseGemsString(awlrMap['status']),
          aglrLevel: parseGemsDouble(awlrMap['level']),
          aglrTimestamp:
              parseGemsDate(awlrMap['timestamp']) ??
              parseGemsDate(liveMap['aglr']),
          flowStatus: parseGemsString(flowMap['status']),
          flowRate: parseGemsDouble(
            flowMap['flow_rate'] ??
                flowMap['value'] ??
                flowMap['debit'] ??
                flowMap['level'],
          ),
          flowUnit:
              parseGemsString(flowMap['unit'] ?? flowMap['flow_unit']) ?? 'l/s',
          flowTimestamp:
              parseGemsDate(flowMap['timestamp']) ??
              parseGemsDate(liveMap['flow_meter'] ?? liveMap['flowmeter']),
          waterQuality: wqValues,
          waterQualityTimestamp:
              parseGemsDate(waterQualityMap['timestamp']) ??
              parseGemsDate(liveMap['water_quality']),
        ),
      );
    }

    final snapshot = GemsSnapshot(
      wells: wells,
      allBalai: allBalai,
      referenceTime: referenceTime,
      computedAt: parseGemsDate(metaMap['computed_at']),
    );
    _snapshot = snapshot;
    return snapshot;
  }

  /// `status_config` bisa datang sebagai objek atau string JSON.
  static Object? _decodeMaybeJson(Object? value) {
    if (value is String && value.trim().startsWith('{')) {
      try {
        return jsonDecode(value);
      } catch (_) {
        return null;
      }
    }
    return value;
  }

  Future<GemsDeviceDetail?> fetchDeviceDetail(String kodeIntegrasi) async {
    final body = await _getJson(
      '/api/device/find-by-kode-integrasi',
      query: {'kode_integrasi': kodeIntegrasi},
    );
    final data = _dataOf(body);
    if (data is! Map<String, dynamic>) return null;
    return _parseDeviceDetail(data, kodeIntegrasi);
  }

  /// Semua perangkat GeMS sekaligus (satu permintaan), termasuk ambang batas
  /// `status_config` dan `feature_ids`. Kunci: kode integrasi.
  ///
  /// Respons cukup besar (±800 KB), jadi dipakai seperlunya saja.
  Future<Map<String, GemsDeviceDetail>> fetchAllDevices() async {
    final body = await _getJson('/api/device');
    final data = _dataOf(body);
    final rows = data is List
        ? data
        : data is Map<String, dynamic> && data['data'] is List
        ? data['data'] as List
        : const <dynamic>[];
    final result = <String, GemsDeviceDetail>{};
    for (final row in rows.whereType<Map<String, dynamic>>()) {
      final kode = parseGemsString(row['kode_integrasi']);
      if (kode == null) continue;
      final detail = _parseDeviceDetail(row, kode);
      if (detail != null) result.putIfAbsent(kode, () => detail);
    }
    return result;
  }

  GemsDeviceDetail? _parseDeviceDetail(
    Map<String, dynamic> data,
    String kodeIntegrasi,
  ) {
    final id = (data['id'] as num?)?.toInt();
    if (id == null) return null;

    final rawFeatureIds = data['feature_ids'];
    final featureIds = <GemsSensorType, int>{};
    if (rawFeatureIds is Map) {
      void addFeature(GemsSensorType type, String key) {
        final value = (rawFeatureIds[key] as num?)?.toInt();
        if (value != null) featureIds[type] = value;
      }

      addFeature(GemsSensorType.aglr, 'awlr');
      addFeature(GemsSensorType.flowMeter, 'flow_meter');
      addFeature(GemsSensorType.waterQuality, 'water_quality');
    }

    return GemsDeviceDetail(
      id: id,
      name: parseGemsString(data['name']) ?? kodeIntegrasi,
      kodeIntegrasi: parseGemsString(data['kode_integrasi']) ?? kodeIntegrasi,
      status: parseGemsString(data['status']),
      hasAglr: data['has_awlr'] == true,
      hasFlowMeter: data['has_flow_meter'] == true,
      hasWaterQuality: data['has_water_quality'] == true,
      latitude: parseGemsDouble(data['latitude']),
      longitude: parseGemsDouble(data['longitude']),
      balai:
          _nestedString(data['balai']) ??
          _nestedString(data['pj']) ??
          _nestedString(data['nm_balai']),
      province:
          _nestedString(data['province']) ?? _nestedString(data['provinsi']),
      city: _nestedString(data['city']) ?? _nestedString(data['kota']),
      district:
          _nestedString(data['district']) ?? _nestedString(data['kecamatan']),
      village:
          _nestedString(data['village']) ?? _nestedString(data['kelurahan']),
      vendorName:
          _nestedString(data['vendor']) ?? _nestedString(data['vendor_name']),
      awlrLastSeenAt: parseGemsString(data['awlr_last_seen_at']),
      flowMeterLastSeenAt: parseGemsString(data['flow_meter_last_seen_at']),
      waterQualityLastSeenAt: parseGemsString(
        data['water_quality_last_seen_at'],
      ),
      awlrStatus: parseGemsString(data['awlr_status']),
      flowMeterStatus: parseGemsString(data['flow_meter_status']),
      waterQualityStatus: parseGemsString(data['water_quality_status']),
      featureIds: featureIds,
      statusConfig: GemsStatusConfig.fromJson(
        _decodeMaybeJson(data['status_config']),
      ),
    );
  }

  Future<List<GemsReadingPoint>> fetchReadings(
    int deviceId,
    GemsSensorType type, {
    String range = '1d',
    String interval = 'raw',
  }) async {
    final body = await _getJson(
      '/api/device/$deviceId/${type.apiSegment}/readings',
      query: {'range': range, 'interval': interval},
    );
    final data = _dataOf(body);
    final rows = data is List
        ? data
        : data is Map<String, dynamic> && data['data'] is List
        ? data['data'] as List
        : const <dynamic>[];

    final readings = <GemsReadingPoint>[];
    for (final row in rows.whereType<Map<String, dynamic>>()) {
      readings.add(
        GemsReadingPoint(
          timestamp: parseGemsDate(
            row['timestamp'] ??
                row['measured_at'] ??
                row['reading_at'] ??
                row['created_at'],
          ),
          value: parseGemsDouble(
            type == GemsSensorType.aglr
                ? row['level'] ?? row['water_level'] ?? row['value']
                : row['flow_rate'] ?? row['debit'] ?? row['value'],
          ),
          metrics: type == GemsSensorType.waterQuality
              ? {
                  for (final field in GemsReadingPoint.waterQualityFields.keys)
                    if (row.containsKey(field))
                      field: parseGemsDouble(row[field]),
                }
              : const {},
        ),
      );
    }

    readings.sort((a, b) {
      final left = a.timestamp;
      final right = b.timestamp;
      if (left == null && right == null) return 0;
      if (left == null) return 1;
      if (right == null) return -1;
      return right.compareTo(left);
    });
    return readings
        .map((reading) => reading.validFor(type))
        .whereType<GemsReadingPoint>()
        .toList();
  }

  String? _nestedString(Object? value) {
    if (value is Map) {
      for (final key in ['full', 'nama', 'name']) {
        final text = parseGemsString(value[key]);
        if (text != null) return text;
      }
      return null;
    }
    return parseGemsString(value);
  }

  Object? _dataOf(Object? body) {
    if (body is! Map<String, dynamic>) return body;
    final success = body['success'];
    if (success == false) {
      final message = body['message'];
      throw GemsApiException(
        message is String && message.isNotEmpty
            ? message
            : 'Gagal memuat data GeMS.',
      );
    }
    return body['data'];
  }

  Future<String> _getBody(
    String path, {
    Map<String, String>? query,
    bool retrying = false,
  }) async {
    final token = await _tokenService.getToken();
    if (token == null) {
      throw GemsApiException('Tidak dapat mengambil token akses publik.');
    }

    final uri = Uri.parse(
      '${AuthService.baseUrl}$path',
    ).replace(queryParameters: query == null || query.isEmpty ? null : query);

    final http.Response response;
    try {
      response = await http
          .get(uri, headers: {'X-Public-Token': token})
          .timeout(const Duration(seconds: 45));
    } on TimeoutException {
      throw GemsApiException('Koneksi timeout saat memuat data GeMS.');
    } on SocketException {
      throw GemsApiException('Tidak dapat terhubung ke server.');
    } catch (_) {
      throw GemsApiException('Terjadi kesalahan saat memuat data GeMS.');
    }

    if (response.statusCode == 401 && !retrying) {
      _tokenService.invalidate();
      return _getBody(path, query: query, retrying: true);
    }
    if (response.statusCode == 429) {
      final seconds = int.tryParse(
        response.headers['retry-after']?.trim() ?? '',
      );
      throw GemsApiException(
        'Server GeMS sedang membatasi permintaan. Coba lagi sebentar lagi.',
        statusCode: 429,
        retryAfter: seconds == null ? null : Duration(seconds: seconds),
      );
    }
    if (response.statusCode != 200) {
      throw GemsApiException(
        'Gagal memuat data GeMS (${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
    return response.body;
  }

  Future<dynamic> _getJson(
    String path, {
    Map<String, String>? query,
    bool retrying = false,
  }) async {
    final body = await _getBody(path, query: query, retrying: retrying);
    try {
      final decoded = body.length >= 32 * 1024
          ? await compute(_decodeGemsJsonIsolate, body)
          : jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final success = decoded['success'];
        if (success == false) {
          final message = decoded['message'];
          throw GemsApiException(
            message is String && message.isNotEmpty
                ? message
                : 'Gagal memuat data GeMS.',
          );
        }
      }
      return decoded;
    } on GemsApiException {
      rethrow;
    } catch (_) {
      throw GemsApiException('Format respons GeMS tidak dikenal.');
    }
  }
}

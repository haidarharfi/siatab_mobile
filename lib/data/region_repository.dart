import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_service.dart';
import 'public_map_token_service.dart';

/// Satu wilayah administratif (provinsi / kota / kecamatan / kelurahan).
class RegionItem {
  const RegionItem(this.id, this.nama);

  final int id;
  final String nama;
}

/// Tingkat wilayah, urut dari atas ke bawah.
enum RegionLevel {
  provinsi('provinsi', null),
  kota('kota', 'id_provinsi'),
  kecamatan('kecamatan', 'id_kota'),
  kelurahan('kelurahan', 'id_kecamatan');

  const RegionLevel(this.model, this.parentColumn);

  /// Nama model di endpoint `/api/public/{model}`.
  final String model;

  /// Kolom induk untuk filter `where`; null untuk provinsi.
  final String? parentColumn;
}

class RegionException implements Exception {
  RegionException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Mengambil daftar wilayah administratif asli dari endpoint publik SIATAB
/// (sama dengan yang dipakai web: `POST /api/public/provinsi|kota|...`).
///
/// Hasilnya disimpan di memori dan di SharedPreferences, jadi dropdown
/// wilayah yang pernah dibuka tetap bisa dipakai saat di lapangan tanpa sinyal.
class RegionRepository {
  RegionRepository(this._tokenService);

  final PublicMapTokenService _tokenService;

  static const _prefsPrefix = 'region_cache_v1:';

  final Map<String, List<RegionItem>> _memory = {};
  final Map<String, Future<List<RegionItem>>> _inFlight = {};

  String _key(RegionLevel level, int? parentId) =>
      '${level.model}:${parentId ?? 0}';

  /// Daftar wilayah pada [level], difilter dengan [parentId] (kecuali provinsi).
  Future<List<RegionItem>> list(RegionLevel level, {int? parentId}) {
    final key = _key(level, parentId);
    final cached = _memory[key];
    if (cached != null) return Future.value(cached);
    return _inFlight[key] ??= _load(
      level,
      parentId,
      key,
    ).whenComplete(() => _inFlight.remove(key));
  }

  Future<List<RegionItem>> _load(
    RegionLevel level,
    int? parentId,
    String key,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final items = await _fetch(level, parentId);
      _memory[key] = items;
      await prefs.setString(
        '$_prefsPrefix$key',
        jsonEncode([
          for (final item in items) [item.id, item.nama],
        ]),
      );
      return items;
    } catch (error) {
      // Offline / server bermasalah: pakai salinan terakhir kalau ada.
      final raw = prefs.getString('$_prefsPrefix$key');
      if (raw != null) {
        final items = [
          for (final row in jsonDecode(raw) as List)
            RegionItem((row[0] as num).toInt(), row[1] as String),
        ];
        _memory[key] = items;
        return items;
      }
      if (error is RegionException) rethrow;
      throw RegionException('Tidak dapat memuat data wilayah.');
    }
  }

  Future<List<RegionItem>> _fetch(
    RegionLevel level,
    int? parentId, {
    bool retrying = false,
  }) async {
    final token = await _tokenService.getToken();
    if (token == null) {
      throw RegionException('Tidak dapat terhubung ke server.');
    }

    final query = <String, dynamic>{
      'requireTotalCount': false,
      'take': 1000,
      'select': ['id', 'nama'],
      if (level.parentColumn != null && parentId != null)
        'where': [level.parentColumn, '=', parentId],
    };

    final response = await http
        .post(
          Uri.parse('${AuthService.baseUrl}/api/public/${level.model}'),
          headers: {
            'X-Public-Token': token,
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({'data': query}),
        )
        .timeout(const Duration(seconds: 20));

    if ((response.statusCode == 401 || response.statusCode == 403) &&
        !retrying) {
      _tokenService.invalidate();
      return _fetch(level, parentId, retrying: true);
    }
    if (response.statusCode != 200) {
      throw RegionException('Server wilayah membalas ${response.statusCode}.');
    }

    final body = jsonDecode(response.body);
    final envelope = body is Map ? body['data'] : null;
    final rows = envelope is Map ? envelope['data'] : null;
    if (rows is! List) {
      throw RegionException('Format data wilayah tidak dikenali.');
    }
    final items = [
      for (final row in rows)
        if (row is Map && row['id'] is num && row['nama'] is String)
          RegionItem(
            (row['id'] as num).toInt(),
            (row['nama'] as String).trim(),
          ),
    ]..sort((a, b) => a.nama.compareTo(b.nama));
    return items;
  }
}

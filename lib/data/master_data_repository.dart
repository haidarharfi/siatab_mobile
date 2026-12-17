import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_service.dart';
import 'public_map_token_service.dart';
import 'region_repository.dart' show RegionItem, RegionLevel, RegionRepository;

/// Data master yang dipakai form tambah infrastruktur (sama dengan dropdown
/// di form website: `api/data/balai`, `wilayahSungai`, `daerahAliranSungai`,
/// `cat`).
enum MasterKind {
  balai('balai', 'master_balai', 'Balai'),
  wilayahSungai('wilayahSungai', 'master_ws', 'Wilayah Sungai'),
  das('daerahAliranSungai', 'master_das', 'DAS'),
  cat('cat', 'master_cat', 'CAT');

  const MasterKind(this.model, this.table, this.label);

  /// Nama model di `/api/public/{model}`.
  final String model;

  /// Nama tabel (untuk `select`).
  final String table;

  final String label;
}

class MasterDataException implements Exception {
  MasterDataException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Mengambil data master lewat endpoint publik (token `X-Public-Token`) dan
/// menyimpannya di memori + SharedPreferences supaya tetap tersedia offline.
class MasterDataRepository {
  MasterDataRepository(this._tokenService);

  final PublicMapTokenService _tokenService;

  static const _prefsPrefix = 'master_cache_v1:';

  /// Batas `take` endpoint publik (PUBLIC_MAX_TAKE di backend). DAS ±8.400.
  static const _take = 10000;

  final Map<MasterKind, List<RegionItem>> _memory = {};
  final Map<MasterKind, Future<List<RegionItem>>> _inFlight = {};

  Future<List<RegionItem>> list(MasterKind kind) {
    final cached = _memory[kind];
    if (cached != null) return Future.value(cached);
    // Blok `{}` penting: `remove` mengembalikan Future itu sendiri, dan
    // whenComplete akan menunggu Future yang dikembalikan callback (deadlock).
    return _inFlight[kind] ??= _load(kind).whenComplete(() {
      _inFlight.remove(kind);
    });
  }

  /// Id untuk [nama] (pencocokan tanpa beda huruf besar/kecil).
  Future<int?> idOf(MasterKind kind, String? nama) async {
    final wanted = nama?.trim().toLowerCase();
    if (wanted == null || wanted.isEmpty) return null;
    final items = await list(kind);
    for (final item in items) {
      if (item.nama.toLowerCase() == wanted) return item.id;
    }
    return null;
  }

  Future<List<RegionItem>> _load(MasterKind kind) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_prefsPrefix${kind.name}';
    try {
      final items = await _fetch(kind);
      _memory[kind] = items;
      await prefs.setString(
        key,
        jsonEncode([
          for (final item in items) [item.id, item.nama],
        ]),
      );
      return items;
    } catch (error) {
      final raw = prefs.getString(key);
      if (raw != null) {
        final items = [
          for (final row in jsonDecode(raw) as List)
            RegionItem((row[0] as num).toInt(), row[1] as String),
        ];
        _memory[kind] = items;
        return items;
      }
      if (error is MasterDataException) rethrow;
      throw MasterDataException('Tidak dapat memuat data ${kind.label}.');
    }
  }

  Future<List<RegionItem>> _fetch(
    MasterKind kind, {
    bool retrying = false,
  }) async {
    final token = await _tokenService.getToken();
    if (token == null) {
      throw MasterDataException('Tidak dapat terhubung ke server.');
    }

    final response = await http
        .post(
          Uri.parse('${AuthService.baseUrl}/api/public/${kind.model}'),
          headers: {
            'X-Public-Token': token,
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'data': {
              'requireTotalCount': false,
              'take': _take,
              'select': ['${kind.table}.id', '${kind.table}.nama'],
            },
          }),
        )
        .timeout(const Duration(seconds: 30));

    if ((response.statusCode == 401 || response.statusCode == 403) &&
        !retrying) {
      _tokenService.invalidate();
      return _fetch(kind, retrying: true);
    }
    if (response.statusCode != 200) {
      throw MasterDataException(
        'Server data ${kind.label} membalas ${response.statusCode}.',
      );
    }

    final body = jsonDecode(response.body);
    final envelope = body is Map ? body['data'] : null;
    final rows = envelope is Map ? envelope['data'] : null;
    if (rows is! List) {
      throw MasterDataException('Format data ${kind.label} tidak dikenali.');
    }
    final seen = <int>{};
    final items = [
      for (final row in rows)
        if (row is Map &&
            row['id'] is num &&
            row['nama'] is String &&
            seen.add((row['id'] as num).toInt()))
          RegionItem(
            (row['id'] as num).toInt(),
            (row['nama'] as String).trim(),
          ),
    ]..sort((a, b) => a.nama.compareTo(b.nama));
    return items;
  }
}

/// Id wilayah (provinsi → kelurahan) dari nama yang dipilih di form.
class RegionIds {
  const RegionIds({this.provinsi, this.kota, this.kecamatan, this.kelurahan});

  final int? provinsi;
  final int? kota;
  final int? kecamatan;
  final int? kelurahan;
}

/// Mengubah nama wilayah pilihan form menjadi id (memakai cache
/// [RegionRepository], jadi tidak menambah request bila sudah pernah dibuka).
Future<RegionIds> resolveRegionIds(
  RegionRepository regions, {
  String? provinsi,
  String? kota,
  String? kecamatan,
  String? kelurahan,
}) async {
  Future<int?> find(RegionLevel level, int? parentId, String? nama) async {
    final wanted = nama?.trim().toLowerCase();
    if (wanted == null || wanted.isEmpty) return null;
    if (level != RegionLevel.provinsi && parentId == null) return null;
    final items = await regions.list(level, parentId: parentId);
    for (final item in items) {
      if (item.nama.toLowerCase() == wanted) return item.id;
    }
    return null;
  }

  final provId = await find(RegionLevel.provinsi, null, provinsi);
  final kotaId = await find(RegionLevel.kota, provId, kota);
  final kecId = await find(RegionLevel.kecamatan, kotaId, kecamatan);
  final kelId = await find(RegionLevel.kelurahan, kecId, kelurahan);
  return RegionIds(
    provinsi: provId,
    kota: kotaId,
    kecamatan: kecId,
    kelurahan: kelId,
  );
}

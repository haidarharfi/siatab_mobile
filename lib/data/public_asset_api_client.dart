import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show compute;
import 'package:http/http.dart' as http;

import '../models/water_asset.dart';
import 'auth_service.dart';
import 'public_map_token_service.dart';

dynamic _decodePublicJsonIsolate(String raw) => jsonDecode(raw);

class PublicAssetException implements Exception {
  PublicAssetException(this.message);

  final String message;

  @override
  String toString() => message;
}

class PublicAssetPage {
  const PublicAssetPage({required this.data, required this.totalCount});

  final List<Map<String, dynamic>> data;
  final int? totalCount;
}

/// Reads the read-only public asset endpoints so guests can browse map markers
/// and the Data tab without signing in. These endpoints are token-gated with
/// the same `X-Public-Token` used by the thematic map layers.
class PublicAssetApiClient {
  PublicAssetApiClient(this._tokenService);

  final PublicMapTokenService _tokenService;

  static const pageSize = 2000;

  Future<PublicAssetPage> fetchPage(
    AssetCategory category, {
    required int skip,
    int take = pageSize,
    bool includeTotalCount = false,
    bool retrying = false,
  }) async {
    final token = await _tokenService.getToken();
    if (token == null) {
      throw PublicAssetException('Tidak dapat mengambil token akses publik.');
    }

    final uri = Uri.parse('${AuthService.baseUrl}${category.publicApiPath}');
    final request = http.Request('GET', uri)
      ..headers['X-Public-Token'] = token
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode(
        _queryBody(
          category,
          skip: skip,
          take: take,
          includeTotalCount: includeTotalCount,
        ),
      );

    final http.Response response;
    final client = http.Client();
    try {
      final streamed = await client
          .send(request)
          .timeout(const Duration(seconds: 30));
      response = await http.Response.fromStream(
        streamed,
      ).timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw PublicAssetException('Koneksi timeout saat memuat data publik.');
    } on SocketException {
      throw PublicAssetException('Tidak dapat terhubung ke server.');
    } catch (_) {
      throw PublicAssetException('Terjadi kesalahan saat memuat data publik.');
    } finally {
      client.close();
    }

    if (response.statusCode == 401 && !retrying) {
      _tokenService.invalidate();
      return fetchPage(
        category,
        skip: skip,
        take: take,
        includeTotalCount: includeTotalCount,
        retrying: true,
      );
    }
    if (response.statusCode != 200) {
      throw PublicAssetException(
        'Gagal memuat data publik (${response.statusCode}).',
      );
    }

    final decoded = response.body.length >= 32 * 1024
        ? await compute(_decodePublicJsonIsolate, response.body)
        : jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw PublicAssetException('Format respons data publik tidak dikenal.');
    }
    if (decoded['success'] == false) {
      final message = decoded['message'];
      throw PublicAssetException(
        message is String && message.isNotEmpty
            ? message
            : 'Gagal memuat data publik.',
      );
    }

    final data = decoded['data'];
    if (data is! Map<String, dynamic>) {
      throw PublicAssetException('Format respons data publik tidak dikenal.');
    }

    final rows = data['data'];
    if (rows is! List) {
      throw PublicAssetException('Format respons data publik tidak dikenal.');
    }

    return PublicAssetPage(
      data: rows.cast<Map<String, dynamic>>(),
      totalCount: (data['totalCount'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> _queryBody(
    AssetCategory category, {
    required int skip,
    required int take,
    required bool includeTotalCount,
  }) {
    final config = _categoryQuery(category);
    return {
      'data': {
        'take': take,
        'skip': skip,
        if (includeTotalCount) 'requireTotalCount': true,
        'select': config.select,
        'addSelect': _addSelect,
        'join': _joins(config.table),
      },
    };
  }

  static const _addSelect = [
    'master_balai.nama AS nm_balai',
    'provinsi.nama AS nm_provinsi',
    'kota.nama AS nm_kota',
    'kecamatan.nama AS nm_kecamatan',
    'kelurahan.nama AS nm_kelurahan',
  ];

  List<Map<String, dynamic>> _joins(String table) {
    return [
      {
        'on': ['master_balai.id', '=', '$table.balai_id'],
        'type': 'join',
        'table': 'master_balai',
        'clousure': {
          'where': ['master_balai.deleted_at', 'isnull', null],
        },
      },
      {
        'on': ['provinsi.id', '=', '$table.provinsi_id'],
        'type': 'leftJoin',
        'table': 'provinsi',
        'clousure': {
          'where': ['provinsi.deleted_at', 'isnull', null],
        },
      },
      {
        'on': ['kota.id', '=', '$table.kota_id'],
        'type': 'leftJoin',
        'table': 'kota',
        'clousure': {
          'where': ['kota.deleted_at', 'isnull', null],
        },
      },
      {
        'on': ['kecamatan.id', '=', '$table.kecamatan_id'],
        'type': 'leftJoin',
        'table': 'kecamatan',
        'clousure': {
          'where': ['kecamatan.deleted_at', 'isnull', null],
        },
      },
      {
        'on': ['kelurahan.id', '=', '$table.kelurahan_id'],
        'type': 'leftJoin',
        'table': 'kelurahan',
        'clousure': {
          'where': ['kelurahan.deleted_at', 'isnull', null],
        },
      },
    ];
  }

  _CategoryQuery _categoryQuery(AssetCategory category) {
    return switch (category) {
      AssetCategory.sumur => const _CategoryQuery(
        table: 'sumur',
        select: [
          'sumur.id',
          'sumur.kodefikasi',
          'sumur.nama_sumur',
          'sumur.nama_sumur_new',
          'sumur.kode_sumur',
          'sumur.nama_sistem',
          'sumur.nama_cat',
          'sumur.lat',
          'sumur.lng',
          'sumur.status_operasi',
          'sumur.debit_andalan',
          'sumur.debit_awal',
          'sumur.manfaat_luas_di_awal',
          'sumur.manfaat_luas_di_saat_ini',
          'sumur.manfaat_jiwa',
          'sumur.fungsi_sumur',
          'sumur.verify_status',
          'sumur.verify_note',
          'sumur.data_filled_percentage',
          'sumur.balai_id',
          'sumur.provinsi_id',
          'sumur.kota_id',
          'sumur.kecamatan_id',
          'sumur.kelurahan_id',
        ],
      ),
      AssetCategory.mataAir => const _CategoryQuery(
        table: 'mata_air',
        select: [
          'mata_air.id',
          'mata_air.kodefikasi',
          'mata_air.nama_objek',
          'mata_air.nama_sistem',
          'mata_air.nama_cat',
          'mata_air.lat',
          'mata_air.lng',
          'mata_air.status_operasi',
          'mata_air.manfaat_debit',
          'mata_air.manfaat_jiwa',
          'mata_air.verify_status',
          'mata_air.verify_note',
          'mata_air.data_filled_percentage',
          'mata_air.balai_id',
          'mata_air.provinsi_id',
          'mata_air.kota_id',
          'mata_air.kecamatan_id',
          'mata_air.kelurahan_id',
        ],
      ),
      AssetCategory.intakeSungai => const _CategoryQuery(
        table: 'sungai',
        select: [
          'sungai.id',
          'sungai.kodefikasi',
          'sungai.nama_objek',
          'sungai.nama_sungai',
          'sungai.nama_sistem',
          'sungai.lat',
          'sungai.lng',
          'sungai.status_operasi',
          'sungai.manfaat_debit',
          'sungai.manfaat_jiwa',
          'sungai.verify_status',
          'sungai.verify_note',
          'sungai.data_filled_percentage',
          'sungai.balai_id',
          'sungai.provinsi_id',
          'sungai.kota_id',
          'sungai.kecamatan_id',
          'sungai.kelurahan_id',
        ],
      ),
      AssetCategory.pahAbsah => const _CategoryQuery(
        table: 'pah',
        select: [
          'pah.id',
          'pah.kodefikasi',
          'pah.nama_objek',
          'pah.lat',
          'pah.lng',
          'pah.status_operasi',
          'pah.verify_status',
          'pah.verify_note',
          'pah.data_filled_percentage',
          'pah.balai_id',
          'pah.provinsi_id',
          'pah.kota_id',
          'pah.kecamatan_id',
          'pah.kelurahan_id',
        ],
      ),
      // Tidak dipakai untuk publik, tetapi switch harus lengkap.
      AssetCategory.embung => const _CategoryQuery(
        table: 'embung',
        select: [
          'embung.id',
          'embung.nama_embung',
          'embung.lat',
          'embung.lng',
          'embung.status_operasi',
          'embung.balai_id',
        ],
      ),
    };
  }
}

class _CategoryQuery {
  const _CategoryQuery({required this.table, required this.select});

  final String table;
  final List<String> select;
}

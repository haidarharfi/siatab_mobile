import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute, debugPrint;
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

  /// Foto profil embung dari endpoint detail peta publik (sama dengan
  /// website): foto unggahan SIATAB dulu, lalu cover WRDC sebagai cadangan.
  /// Null bila embung belum punya foto.
  Future<String?> fetchEmbungPhotoUrl(String embungId) async {
    final token = await _tokenService.getToken();
    if (token == null) return null;
    final uri = Uri.parse(
      '${AuthService.baseUrl}/api/v2/public/map/embung/$embungId',
    );
    final response = await http
        .get(uri, headers: {'X-Public-Token': token})
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) return null;
    final decoded = jsonDecode(response.body);
    final data = decoded is Map<String, dynamic> ? decoded['data'] : null;
    final images = data is Map<String, dynamic> ? data['images'] : null;
    if (images is! List || images.isEmpty) return null;
    final first = images.first;
    final path = first is Map ? first['filepath'] : null;
    if (path is! String || path.trim().isEmpty) return null;
    return normalizePhotoUrl(path);
  }

  static const _wrdcPhotoHost = 'pdsda.sda.pu.go.id';

  /// Unduh foto embung dengan batas waktu (Image.network bisa menunggu
  /// tanpa akhir bila server foto tidak terjangkau).
  ///
  /// Foto WRDC (pdsda) untuk pengguna login diambil lewat proxy backend
  /// `/api/download/embung/external` — sama dengan website — karena server
  /// pdsda sering tidak bisa dijangkau langsung dari jaringan pengguna.
  /// Null bila semua cara gagal.
  Future<Uint8List?> fetchPhotoBytes(String url, {String? bearerToken}) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return null;
    final attempts = <(Uri, Map<String, String>)>[
      if (uri.host == _wrdcPhotoHost && bearerToken != null)
        (
          Uri.parse(
            '${AuthService.baseUrl}/api/download/embung/external',
          ).replace(queryParameters: {'url': url}),
          {'Authorization': 'Bearer $bearerToken'},
        ),
      (uri, const {}),
    ];
    for (final (target, headers) in attempts) {
      try {
        final response = await http
            .get(target, headers: headers)
            .timeout(const Duration(seconds: 20));
        final type = response.headers['content-type'] ?? '';
        if (response.statusCode == 200 &&
            response.bodyBytes.isNotEmpty &&
            !type.contains('json') &&
            !type.contains('html')) {
          return response.bodyBytes;
        }
      } catch (error) {
        debugPrint('Gagal mengunduh foto ($target): $error');
      }
    }
    return null;
  }

  /// Foto WRDC tersimpan sebagai `http://pdsda...` dengan spasi di path.
  /// Android memblokir http biasa, dan server itu sendiri mengalihkan ke
  /// https — jadi langsung pakai https dan encode spasinya.
  static String normalizePhotoUrl(String url) {
    var result = url.trim();
    if (result.startsWith('http://')) {
      result = 'https://${result.substring('http://'.length)}';
    }
    return result.replaceAll(' ', '%20');
  }

  Future<PublicAssetPage> fetchPage(
    AssetCategory category, {
    required int skip,
    int take = pageSize,
    bool includeTotalCount = false,
    bool retrying = false,
    String? bearerToken,
  }) async {
    // Mode login: query yang sama dikirim ke `/api/data/{tabel}` (dipakai
    // halaman admin website) dengan token login, tanpa filter peta publik.
    final private = bearerToken != null;
    final String? token = private ? null : await _tokenService.getToken();
    if (!private && token == null) {
      throw PublicAssetException('Tidak dapat mengambil token akses publik.');
    }

    final uri = Uri.parse(
      private
          ? '${AuthService.baseUrl}/api/data/${_categoryQuery(category).table}'
          : '${AuthService.baseUrl}${category.publicApiPath}',
    );
    final request = http.Request(private ? 'POST' : 'GET', uri)
      ..headers['Content-Type'] = 'application/json'
      ..headers['Accept'] = 'application/json'
      ..body = jsonEncode(
        _queryBody(
          category,
          skip: skip,
          take: take,
          includeTotalCount: includeTotalCount,
          private: private,
        ),
      );
    if (private) {
      request.headers['Authorization'] = 'Bearer $bearerToken';
    } else {
      request.headers['X-Public-Token'] = token!;
    }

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

    if (response.statusCode == 401 && private) {
      throw PublicAssetException('Sesi berakhir, silakan login kembali.');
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
    bool private = false,
  }) {
    final config = _categoryQuery(category);
    final where = private ? config.privateWhere : config.where;
    return {
      'data': {
        'take': take,
        'skip': skip,
        if (includeTotalCount) 'requireTotalCount': true,
        'select': config.select,
        'addSelect': config.regionJoins ? _addSelect : _balaiAddSelect,
        'join': config.regionJoins
            ? _joins(config.table)
            : [_balaiLeftJoin(config.table)],
        if (where.isNotEmpty) 'where': where,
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

  static const _balaiAddSelect = ['master_balai.nama AS nm_balai'];

  /// Embung: balai boleh kosong (sama seperti peta publik website).
  Map<String, dynamic> _balaiLeftJoin(String table) => {
    'on': ['master_balai.id', '=', '$table.balai_id'],
    'type': 'leftJoin',
    'table': 'master_balai',
    'clousure': {
      'where': ['master_balai.deleted_at', 'isnull', null],
    },
  };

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
      // Kolom embung berbeda dari infrastruktur lain: wilayah berupa teks
      // (tanpa *_id), jadi tidak perlu join wilayah. Filter disamakan dengan
      // peta publik website (MapController::embung): kewenangan Pusat dan
      // bukan "Tahap Rencana"/"Potensi".
      AssetCategory.embung => const _CategoryQuery(
        table: 'embung',
        regionJoins: false,
        select: [
          'embung.id',
          'embung.wrdc_id',
          'embung.nama_infrastruktur',
          'embung.latitude',
          'embung.longitude',
          'embung.status_operasi',
          'embung.volume_infrastruktur_desain_m3',
          'embung.provinsi',
          'embung.kota_kabupaten',
          'embung.kecamatan',
          'embung.kelurahan',
          'embung.verify_status',
          'embung.verify_note',
          'embung.balai_id',
        ],
        where: [
          ['embung.deleted_at', 'isnull', null],
          ['embung.kewenangan', '=', 'Pusat'],
          ['embung.status_bangunan', '<>', 'Tahap Rencana'],
          ['embung.status_bangunan', '<>', 'Potensi'],
        ],
        // Mode login: semua embung seperti halaman admin website.
        privateWhere: [
          ['embung.deleted_at', 'isnull', null],
        ],
      ),
    };
  }
}

class _CategoryQuery {
  const _CategoryQuery({
    required this.table,
    required this.select,
    this.regionJoins = true,
    this.where = const [],
    this.privateWhere = const [],
  });

  final String table;
  final List<String> select;

  /// Join master_balai + provinsi/kota/kecamatan/kelurahan lewat kolom *_id.
  final bool regionJoins;

  /// Filter tambahan (format DevExtreme), mis. untuk embung.
  final List<List<Object?>> where;

  /// Filter untuk mode login (`/api/data/{tabel}`).
  final List<List<Object?>> privateWhere;
}

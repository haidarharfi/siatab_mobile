import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/infra_quality.dart';
import '../models/verification_chat.dart';
import '../models/water_asset.dart';
import 'auth_service.dart';
import 'public_map_token_service.dart';

class VerificationException implements Exception {
  VerificationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Satu data yang sedang diajukan untuk dihapus oleh operator.
class DeleteRequestItem {
  const DeleteRequestItem({
    required this.category,
    required this.id,
    required this.name,
    this.kode,
    this.balai,
    this.note,
    this.requestedAt,
  });

  final AssetCategory category;
  final int id;
  final String name;
  final String? kode;
  final String? balai;
  final String? note;
  final DateTime? requestedAt;
}

/// Endpoint verifikasi & persetujuan hapus (sama dengan website):
/// - `GET  /api/{model}/{id}/edit`                 data lengkap record
/// - `PATCH /api/verify/{model}/{id}`              ubah status verifikasi
/// - `PATCH /api/verify-note/{model}/{id}`         simpan percakapan
/// - `POST /api/verify-note/{model}/{id}/attachment` unggah gambar
/// - `GET  /api/delete-request/pending-count`      jumlah pengajuan hapus
/// - `POST /api/data/{model}`                      daftar pengajuan hapus
/// - `PATCH /api/{model}/{id}/approveDelete|rejectDelete`
class VerificationService {
  VerificationService(this._auth, this._publicToken, {http.Client? client})
    : _client = client ?? http.Client();

  final AuthService _auth;
  final PublicMapTokenService _publicToken;
  final http.Client _client;

  final Map<AssetCategory, List<RequiredField>> _formFields = {};

  static const _timeout = Duration(seconds: 30);

  /// Bagian `{model}` dari `/api/verify/{model}` (typeInfra website).
  static String model(AssetCategory c) => AuthService.apiModel(c);

  /// Alias tabel untuk kolom query DevExtreme.
  static String tableAlias(AssetCategory c) => switch (c) {
    AssetCategory.sumur => 'sumur',
    AssetCategory.mataAir => 'mata_air',
    AssetCategory.intakeSungai => 'sungai',
    AssetCategory.pahAbsah => 'pah',
    AssetCategory.embung => 'embung',
  };

  /// Kolom nama per kategori.
  static String nameColumn(AssetCategory c) => switch (c) {
    AssetCategory.sumur => 'nama_sumur_new',
    AssetCategory.embung => 'nama_infrastruktur',
    _ => 'nama_objek',
  };

  /// Kategori yang memakai `delete-request/pending-count` key ini.
  static String pendingKey(AssetCategory c) => switch (c) {
    AssetCategory.pahAbsah => 'pah',
    _ => model(c),
  };

  /// Id numerik server dari [WaterAsset.id] (`kategori-id`).
  static int? rawId(WaterAsset asset) =>
      int.tryParse(asset.id.substring(asset.id.lastIndexOf('-') + 1));

  Map<String, String> _headers({bool json = true}) {
    final token = _auth.token;
    if (token == null) {
      throw VerificationException(
        'Fitur ini butuh login dengan akun asli (bukan mode pratinjau).',
      );
    }
    return {
      'Authorization': 'Bearer $token',
      'Accept': 'application/json',
      if (json) 'Content-Type': 'application/json',
    };
  }

  Future<http.Response> _send(Future<http.Response> Function() call) async {
    try {
      return await call().timeout(_timeout);
    } on TimeoutException {
      throw VerificationException('Koneksi ke server timeout.');
    } on SocketException {
      throw VerificationException('Tidak dapat terhubung ke server.');
    }
  }

  /// Pesan error dari respons server (dipakai juga oleh test).
  @visibleForTesting
  static String errorMessage(http.Response response, String fallback) {
    String? message;
    try {
      final body = jsonDecode(response.body);
      if (body is Map) {
        final m = body['message'];
        if (m is String && m.trim().isNotEmpty) message = m.trim();
        final errors = body['errors'];
        if (errors is Map && errors.isNotEmpty) {
          final first = errors.values.first;
          if (first is List && first.isNotEmpty) message = '${first.first}';
        }
      }
    } catch (_) {}
    return switch (response.statusCode) {
      401 => 'Sesi berakhir, silakan login kembali.',
      403 =>
        '${message ?? 'Akun Anda tidak punya izin untuk aksi ini.'} '
            '${AuthService.contactAdminHint}',
      404 => 'Data tidak ditemukan (mungkin sudah dihapus).',
      413 => 'Ukuran file terlalu besar.',
      >= 500 => 'Server sedang bermasalah. Coba lagi nanti.',
      _ => message ?? fallback,
    };
  }

  void _ensureOk(http.Response response, String fallback) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      try {
        final body = jsonDecode(response.body);
        if (body is Map && body['success'] == false) {
          throw VerificationException(
            '${body['message'] ?? fallback}'.trim().isEmpty
                ? fallback
                : '${body['message'] ?? fallback}',
          );
        }
      } on FormatException {
        // Respons bukan JSON tapi status sukses: anggap berhasil.
      }
      return;
    }
    throw VerificationException(errorMessage(response, fallback));
  }

  Uri _uri(String path, [Map<String, String>? query]) => Uri.parse(
    '${AuthService.baseUrl}/api/$path',
  ).replace(queryParameters: query);

  /// Data lengkap satu record (sama dengan form verifikasi website).
  Future<Map<String, dynamic>> fetchRecord(AssetCategory c, int id) async {
    final response = await _send(
      () => _client.get(
        _uri('${model(c)}/$id/edit', {'key': 'id'}),
        headers: _headers(),
      ),
    );
    _ensureOk(response, 'Gagal memuat data.');
    final body = jsonDecode(response.body);
    if (body is Map<String, dynamic>) {
      final data = body['data'];
      if (body['id'] == null && data is Map<String, dynamic>) return data;
      return body;
    }
    throw VerificationException('Format data tidak dikenali.');
  }

  /// Kolom wajib dari formSetting website (di-cache per kategori).
  Future<List<RequiredField>> requiredFields(AssetCategory c) async {
    final cached = _formFields[c];
    if (cached != null) return cached;
    final token = await _publicToken.getToken();
    final response = await _send(
      () => _client.get(
        _uri('storage/formSetting/${formSettingName(c)}.json'),
        headers: {'Accept': 'application/json', 'X-Public-Token': ?token},
      ),
    );
    _ensureOk(response, 'Gagal memuat daftar kolom wajib.');
    final body = jsonDecode(response.body);
    final items = body is Map
        ? (body['data'] is Map ? body['data']['formOption'] : null)
        : null;
    final list = items is Map ? items['items'] : null;
    if (list is! List) {
      throw VerificationException('Format daftar kolom wajib tidak dikenali.');
    }
    return _formFields[c] = requiredFieldsFromForm(list);
  }

  /// Simpan percakapan (`verify_note`) — seluruh daftar pesan dikirim.
  Future<String> saveNote(
    AssetCategory c,
    int id,
    List<Object> messages,
  ) async {
    final note = serializeVerificationChat(messages);
    final response = await _send(
      () => _client.patch(
        _uri('verify-note/${model(c)}/$id'),
        headers: _headers(),
        body: jsonEncode({'verify_note': note}),
      ),
    );
    _ensureOk(response, 'Gagal menyimpan percakapan verifikasi.');
    try {
      final body = jsonDecode(response.body);
      if (body is Map && body['verify_note'] is String) {
        return body['verify_note'] as String;
      }
    } catch (_) {}
    return note;
  }

  /// Unggah gambar lampiran percakapan; hasilnya dipakai di pesan baru.
  Future<ChatAttachment> uploadAttachment(
    AssetCategory c,
    int id,
    File file,
  ) async {
    final request =
        http.MultipartRequest(
            'POST',
            _uri('verify-note/${model(c)}/$id/attachment'),
          )
          ..headers.addAll(_headers(json: false))
          ..files.add(
            await http.MultipartFile.fromPath('attachment', file.path),
          );
    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _client.send(request).timeout(const Duration(minutes: 2)),
      );
    } on TimeoutException {
      throw VerificationException('Unggah gambar timeout.');
    } on SocketException {
      throw VerificationException('Tidak dapat terhubung ke server.');
    }
    _ensureOk(response, 'Gagal mengunggah gambar percakapan.');
    final body = jsonDecode(response.body) as Map;
    return ChatAttachment(
      url: '${body['url']}',
      name: '${body['name'] ?? file.uri.pathSegments.last}',
      mimeType: '${body['mime_type'] ?? 'image/*'}',
      size: (body['size'] as num?)?.toInt() ?? 0,
    );
  }

  /// Ubah status verifikasi. `ditolak` / `perlu perbaikan` dinormalisasi ke
  /// `verifikasi ulang` (sama dengan website & backend).
  Future<String> verify(
    AssetCategory c,
    int id, {
    required String status,
    required String? note,
  }) async {
    final normalized = normalizeVerifyStatus(status);
    final response = await _send(
      () => _client.patch(
        _uri('verify/${model(c)}/$id'),
        headers: _headers(),
        body: jsonEncode({'verify_status': normalized, 'verify_note': note}),
      ),
    );
    _ensureOk(response, 'Gagal memperbarui status verifikasi.');
    return normalized;
  }

  static String normalizeVerifyStatus(String status) =>
      const {'ditolak', 'perlu perbaikan'}.contains(status)
      ? 'verifikasi ulang'
      : status;

  /// Jumlah pengajuan hapus per kategori (hanya kategori yang diizinkan).
  Future<Map<AssetCategory, int>> pendingDeleteCounts() async {
    final response = await _send(
      () => _client.get(
        _uri('delete-request/pending-count'),
        headers: _headers(),
      ),
    );
    _ensureOk(response, 'Gagal memuat jumlah pengajuan hapus.');
    return parsePendingCounts(jsonDecode(response.body));
  }

  @visibleForTesting
  static Map<AssetCategory, int> parsePendingCounts(Object? body) {
    final data = body is Map ? body['data'] : null;
    if (data is! Map) return const {};
    return {
      for (final c in AssetCategory.values)
        if (data[pendingKey(c)] is num) c: (data[pendingKey(c)] as num).toInt(),
    };
  }

  /// Status verifikasi semua data kategori [c] (id → verify_status).
  /// Ringan: hanya dua kolom, diambil bertahap.
  Future<Map<int, String?>> fetchVerifyStatuses(AssetCategory c) async {
    const take = 5000;
    final t = tableAlias(c);
    final out = <int, String?>{};
    for (var skip = 0; ; skip += take) {
      final response = await _send(
        () => _client.post(
          _uri('data/${model(c)}'),
          headers: _headers(),
          body: jsonEncode({
            'data': {
              'take': take,
              'skip': skip,
              'select': ['$t.id', '$t.verify_status'],
            },
          }),
        ),
      );
      _ensureOk(response, 'Gagal memuat status verifikasi.');
      final page = parseVerifyStatuses(jsonDecode(response.body));
      out.addAll(page);
      if (page.length < take) break;
    }
    return out;
  }

  @visibleForTesting
  static Map<int, String?> parseVerifyStatuses(Object? body) {
    Object? rows = body is Map ? body['data'] : null;
    if (rows is Map) rows = rows['data'];
    if (rows is! List) return const {};
    return {
      for (final row in rows)
        if (row is Map && row['id'] is num)
          (row['id'] as num).toInt(): row['verify_status'] as String?,
    };
  }

  /// Daftar data berstatus `pengajuan hapus` untuk [c].
  Future<List<DeleteRequestItem>> deleteRequests(AssetCategory c) async {
    final response = await _send(
      () => _client.post(
        _uri('data/${model(c)}'),
        headers: _headers(),
        body: jsonEncode(deleteRequestQuery(c)),
      ),
    );
    _ensureOk(response, 'Gagal memuat daftar pengajuan hapus.');
    return parseDeleteRequests(c, jsonDecode(response.body));
  }

  @visibleForTesting
  static Map<String, dynamic> deleteRequestQuery(AssetCategory c) {
    final t = tableAlias(c);
    return {
      'data': {
        'take': 1000,
        'skip': 0,
        'select': [
          '$t.id',
          '$t.${nameColumn(c)}',
          if (c == AssetCategory.sumur) '$t.nama_sumur',
          if (c != AssetCategory.embung) '$t.kodefikasi',
          '$t.delete_request_note',
          '$t.delete_requested_at',
        ],
        'addSelect': ['master_balai.nama AS nm_balai'],
        'join': [
          {
            'on': ['master_balai.id', '=', '$t.balai_id'],
            'type': 'leftJoin',
            'table': 'master_balai',
          },
        ],
        'where': [
          ['$t.delete_status', '=', 'pengajuan hapus'],
        ],
      },
    };
  }

  @visibleForTesting
  static List<DeleteRequestItem> parseDeleteRequests(
    AssetCategory c,
    Object? body,
  ) {
    Object? rows = body is Map ? body['data'] : null;
    if (rows is Map) rows = rows['data'];
    if (rows is! List) return const [];
    String? str(Object? v) {
      final s = v == null ? '' : '$v'.trim();
      return s.isEmpty ? null : s;
    }

    final items = [
      for (final row in rows)
        if (row is Map && row['id'] is num)
          DeleteRequestItem(
            category: c,
            id: (row['id'] as num).toInt(),
            name:
                str(row[nameColumn(c)]) ??
                str(row['nama_sumur']) ??
                'Tanpa nama',
            kode: str(row['kodefikasi']),
            balai: str(row['nm_balai']),
            note: str(row['delete_request_note']),
            requestedAt: DateTime.tryParse('${row['delete_requested_at']}'),
          ),
    ];
    // Terbaru di atas.
    items.sort((a, b) {
      final ta = a.requestedAt, tb = b.requestedAt;
      if (ta == null && tb == null) return 0;
      if (ta == null || tb == null) return ta == null ? 1 : -1;
      return tb.compareTo(ta);
    });
    return items;
  }

  Future<void> approveDelete(AssetCategory c, int id, String note) =>
      _deleteDecision(c, id, 'approveDelete', note);

  Future<void> rejectDelete(AssetCategory c, int id, String note) {
    if (note.trim().isEmpty) {
      throw VerificationException('Alasan penolakan wajib diisi.');
    }
    return _deleteDecision(c, id, 'rejectDelete', note);
  }

  Future<void> _deleteDecision(
    AssetCategory c,
    int id,
    String action,
    String note,
  ) async {
    final response = await _send(
      () => _client.patch(
        _uri('${model(c)}/$id/$action'),
        headers: _headers(),
        body: jsonEncode({'delete_decision_note': note.trim()}),
      ),
    );
    _ensureOk(response, 'Gagal memproses pengajuan hapus.');
  }
}

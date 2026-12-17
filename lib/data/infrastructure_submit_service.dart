import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;

import 'auth_service.dart';

/// Hasil kirim data infrastruktur baru.
class SubmitResult {
  const SubmitResult._({
    required this.success,
    required this.message,
    this.id,
    this.fieldErrors = const {},
  });

  factory SubmitResult.ok({int? id}) => SubmitResult._(
    success: true,
    message: 'Data berhasil dikirim ke server.',
    id: id,
  );

  factory SubmitResult.failed(
    String message, {
    Map<String, List<String>> fieldErrors = const {},
  }) => SubmitResult._(
    success: false,
    message: message,
    fieldErrors: fieldErrors,
  );

  final bool success;
  final String message;

  /// Id data baru di server (bila dikembalikan).
  final int? id;

  /// Pesan validasi server per field (HTTP 422).
  final Map<String, List<String>> fieldErrors;
}

/// Mengirim data infrastruktur baru ke `POST /api/{model}` — endpoint yang
/// sama dengan tombol Simpan di website (multipart: field biasa + grup JSON
/// + `files[kategori][i]`).
class InfrastructureSubmitService {
  InfrastructureSubmitService(this._auth, {http.Client Function()? client})
    : _clientFactory = client ?? http.Client.new;

  final AuthService _auth;
  final http.Client Function() _clientFactory;

  /// Upload foto/dokumen bisa lama di jaringan lapangan.
  static const _timeout = Duration(minutes: 3);

  Future<SubmitResult> submit({
    required String model,
    required Map<String, Object?> fields,
    Map<String, List<File>> files = const {},
  }) async {
    final token = _auth.token;
    if (token == null) {
      return SubmitResult.failed('Belum login. Silakan login terlebih dahulu.');
    }

    final request =
        http.MultipartRequest(
            'POST',
            Uri.parse('${AuthService.baseUrl}/api/$model'),
          )
          ..headers['Authorization'] = 'Bearer $token'
          ..headers['Accept'] = 'application/json'
          ..fields.addAll(encodeFields(fields));

    for (final entry in files.entries) {
      var index = 0;
      for (final file in entry.value) {
        if (!file.existsSync()) continue;
        request.files.add(
          await http.MultipartFile.fromPath(
            'files[${entry.key}][$index]',
            file.path,
          ),
        );
        index++;
      }
    }

    final client = _clientFactory();
    final http.Response response;
    try {
      final streamed = await client.send(request).timeout(_timeout);
      response = await http.Response.fromStream(streamed).timeout(_timeout);
    } on TimeoutException {
      return SubmitResult.failed(
        'Koneksi timeout saat mengirim data. Data tetap tersimpan sebagai draft.',
      );
    } on SocketException {
      return SubmitResult.failed(
        'Tidak dapat terhubung ke server. Data tetap tersimpan sebagai draft.',
      );
    } catch (_) {
      return SubmitResult.failed('Terjadi kesalahan saat mengirim data.');
    } finally {
      client.close();
    }

    return parseResponse(response.statusCode, response.body);
  }

  /// Field form → string multipart, mengikuti website: nilai null dilewati,
  /// Map/List dikirim sebagai JSON, bool sebagai 1/0.
  @visibleForTesting
  static Map<String, String> encodeFields(Map<String, Object?> fields) {
    final result = <String, String>{};
    fields.forEach((key, value) {
      final cleaned = _clean(value);
      if (cleaned == null) return;
      if (cleaned is Map || cleaned is List) {
        result[key] = jsonEncode(cleaned);
      } else if (cleaned is bool) {
        result[key] = cleaned ? '1' : '0';
      } else {
        result[key] = '$cleaned';
      }
    });
    return result;
  }

  /// Buang null & string kosong (termasuk di dalam grup JSON) supaya server
  /// memakai nilai default-nya, sama seperti field yang tidak diisi di web.
  static Object? _clean(Object? value) {
    if (value == null) return null;
    if (value is String) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    if (value is Map) {
      final map = <String, Object?>{};
      value.forEach((k, v) {
        final cleaned = _clean(v);
        if (cleaned != null) map['$k'] = cleaned;
      });
      return map.isEmpty ? null : map;
    }
    if (value is List) {
      final list = [for (final item in value) ?_clean(item)];
      return list.isEmpty ? null : list;
    }
    return value;
  }

  @visibleForTesting
  static SubmitResult parseResponse(int status, String body) {
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } catch (_) {
      decoded = null;
    }
    final map = decoded is Map ? decoded : const {};
    final serverMessage = map['message'] is String
        ? (map['message'] as String).trim()
        : '';

    if (status == 200 || status == 201) {
      if (map['success'] == false) {
        return SubmitResult.failed(
          serverMessage.isNotEmpty ? serverMessage : 'Server menolak data.',
        );
      }
      final data = map['data'];
      final id = data is Map && data['id'] is num
          ? (data['id'] as num).toInt()
          : null;
      return SubmitResult.ok(id: id);
    }

    if (status == 422) {
      final errors = <String, List<String>>{};
      final raw = map['errors'];
      if (raw is Map) {
        raw.forEach((field, messages) {
          errors['$field'] = [
            if (messages is List)
              for (final m in messages) '$m'
            else
              '$messages',
          ];
        });
      }
      final all = errors.values.expand((m) => m).toList();
      final shown = all.take(5).join('\n');
      final more = all.length > 5 ? '\n(+${all.length - 5} lainnya)' : '';
      final first = shown.isEmpty ? '' : '$shown$more';
      return SubmitResult.failed(
        first.isNotEmpty
            ? 'Data belum lengkap/valid:\n$first'
            : (serverMessage.isNotEmpty
                  ? serverMessage
                  : 'Data belum lengkap atau tidak valid.'),
        fieldErrors: errors,
      );
    }

    final message = switch (status) {
      401 => 'Sesi login berakhir. Silakan login ulang lalu kirim lagi.',
      403 =>
        'Akun Anda tidak punya izin menambah data ini. '
            '${AuthService.contactAdminHint}',
      413 => 'Ukuran foto/berkas terlalu besar untuk dikirim.',
      >= 500 =>
        'Server sedang bermasalah ($status)'
            '${serverMessage.isNotEmpty ? ': $serverMessage' : '.'}',
      _ =>
        serverMessage.isNotEmpty
            ? serverMessage
            : 'Gagal mengirim data ($status).',
    };
    return SubmitResult.failed(message);
  }
}

/// Format tanggal sesuai `dateSerializationFormat` form website.
class SubmitFormat {
  SubmitFormat._();

  static String _two(int v) => v.toString().padLeft(2, '0');

  /// `yyyy/MM/dd` (tgl_operasi sumur, mata air, intake, PAH).
  static String? ymdSlash(DateTime? d) =>
      d == null ? null : '${d.year}/${_two(d.month)}/${_two(d.day)}';

  /// `dd-MM-yyyy` (tanggal embung).
  static String? dmyDash(DateTime? d) =>
      d == null ? null : '${_two(d.day)}-${_two(d.month)}-${d.year}';

  /// Angka dari isian teks (koma desimal diubah ke titik); null bila kosong.
  static String? number(String? text) {
    final t = text?.trim().replaceAll(' ', '');
    if (t == null || t.isEmpty) return null;
    final normalized = t.contains(',') && !t.contains('.')
        ? t.replaceAll(',', '.')
        : t.replaceAll(',', '');
    return double.tryParse(normalized) == null ? t : normalized;
  }

  /// Teks biasa; null bila kosong.
  static String? text(String? value) {
    final t = value?.trim();
    return t == null || t.isEmpty ? null : t;
  }
}

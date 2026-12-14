import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show compute;
import 'package:http/http.dart' as http;

import 'auth_service.dart';

Map<String, dynamic> _decodeJsonMapIsolate(String raw) =>
    jsonDecode(raw) as Map<String, dynamic>;

class ApiPage {
  const ApiPage({
    required this.data,
    required this.currentPage,
    required this.totalPages,
  });

  final List<Map<String, dynamic>> data;
  final int currentPage;
  final int? totalPages;

  bool get hasMore => totalPages != null && currentPage < totalPages!;
}

class ApiException implements Exception {
  ApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient(this._authService);

  final AuthService _authService;

  Future<ApiPage> getPaginated(
    String path, {
    int limit = 100,
    int page = 1,
  }) async {
    final token = _authService.token;
    if (token == null) throw ApiException('Belum login.');

    final uri = Uri.parse(
      '${AuthService.baseUrl}$path',
    ).replace(queryParameters: {'limit': '$limit', 'page': '$page'});

    final http.Response response;
    try {
      response = await http
          .get(uri, headers: {'Authorization': 'Bearer $token'})
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw ApiException('Koneksi ke server timeout. Periksa jaringan Anda.');
    } on SocketException {
      throw ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    } catch (_) {
      throw ApiException('Terjadi kesalahan saat mengambil data.');
    }

    if (response.statusCode == 401) {
      await _authService.logout();
      throw ApiException('Sesi berakhir, silakan login kembali.');
    }
    if (response.statusCode != 200) {
      throw ApiException('Gagal mengambil data (${response.statusCode}).');
    }

    final body = response.body.length >= 32 * 1024
        ? await compute(_decodeJsonMapIsolate, response.body)
        : jsonDecode(response.body) as Map<String, dynamic>;
    final rawData = (body['data'] as List?) ?? [];
    final data = rawData.cast<Map<String, dynamic>>();

    final pageInfo = body['page'] as Map<String, dynamic>?;
    return ApiPage(
      data: data,
      currentPage: (pageInfo?['current'] as num?)?.toInt() ?? page,
      totalPages: (pageInfo?['total'] as num?)?.toInt(),
    );
  }
}

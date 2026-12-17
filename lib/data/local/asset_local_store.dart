import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;
import 'package:sqflite/sqflite.dart';

import '../../models/water_asset.dart';
import 'app_database.dart';

String _encodeRowsIsolate(List<Map<String, dynamic>> rows) => jsonEncode(rows);

List<Map<String, dynamic>> _decodeRowsIsolate(String payload) {
  if (payload.isEmpty) return const [];
  try {
    final decoded = jsonDecode(payload);
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  } catch (_) {
    return const [];
  }
}

/// Cache daftar aset per scope sesi (guest atau akun login).
class AssetLocalStore {
  AssetLocalStore(this._database);

  final AppDatabase _database;

  static const _table = 'asset_cache';
  static const _isolateCharThreshold = 32 * 1024;
  static const _isolateRowThreshold = 150;

  Future<void> saveCategory(
    String scope,
    AssetCategory category,
    List<Map<String, dynamic>> rows,
  ) async {
    final payload = rows.length >= _isolateRowThreshold
        ? await compute(_encodeRowsIsolate, rows)
        : jsonEncode(rows);
    final db = await _database.database;
    await db.insert(_table, {
      'scope': scope,
      'category': category.name,
      'payload': payload,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, dynamic>>> readCategory(
    String scope,
    AssetCategory category,
  ) async {
    final db = await _database.database;
    final payload = await _readPayload(db, scope, category.name);
    return _decodeRows(payload);
  }

  Future<Map<AssetCategory, List<Map<String, dynamic>>>> readAll(
    String scope,
  ) async {
    final db = await _database.database;
    // Jangan SELECT payload sekaligus: payload kategori besar (mis. Embung
    // saat login) bisa melebihi batas CursorWindow Android (~2 MB) sehingga
    // seluruh query gagal. Ambil daftar kategorinya dulu, lalu baca per bagian.
    final result = await db.query(
      _table,
      columns: ['category'],
      where: 'scope = ?',
      whereArgs: [scope],
    );
    final rows = <AssetCategory, List<Map<String, dynamic>>>{};
    for (final row in result) {
      final name = row['category'] as String?;
      final category = _categoryFromName(name);
      if (category == null || name == null) continue;
      try {
        final payload = await _readPayload(db, scope, name);
        rows[category] = await _decodeRows(payload);
      } catch (_) {
        // Satu kategori rusak tidak boleh menggagalkan cache lainnya.
      }
    }
    return rows;
  }

  /// Panjang tiap potongan (karakter). 256K karakter tetap < 1 MB walau
  /// berisi karakter UTF-8 multi-byte, aman di bawah batas CursorWindow.
  static const _chunkChars = 256 * 1024;

  Future<String?> _readPayload(
    Database db,
    String scope,
    String category,
  ) async {
    final meta = await db.rawQuery(
      'SELECT length(payload) AS len FROM $_table '
      'WHERE scope = ? AND category = ? LIMIT 1',
      [scope, category],
    );
    if (meta.isEmpty) return null;
    final length = meta.first['len'];
    if (length is! int || length <= 0) return null;
    final buffer = StringBuffer();
    for (var start = 1; start <= length; start += _chunkChars) {
      final part = await db.rawQuery(
        'SELECT substr(payload, ?, ?) AS part FROM $_table '
        'WHERE scope = ? AND category = ? LIMIT 1',
        [start, _chunkChars, scope, category],
      );
      if (part.isEmpty) break;
      buffer.write(part.first['part'] as String? ?? '');
    }
    return buffer.toString();
  }

  Future<DateTime?> lastUpdated(String scope) async {
    final db = await _database.database;
    final result = await db.rawQuery(
      'SELECT MAX(updated_at) AS updated_at FROM $_table WHERE scope = ?',
      [scope],
    );
    final value = result.isEmpty ? null : result.first['updated_at'];
    if (value is! num) return null;
    return DateTime.fromMillisecondsSinceEpoch(value.toInt());
  }

  Future<void> clearScope(String scope) async {
    final db = await _database.database;
    await db.delete(_table, where: 'scope = ?', whereArgs: [scope]);
  }

  Future<List<Map<String, dynamic>>> _decodeRows(String? payload) async {
    if (payload == null || payload.isEmpty) return const [];
    if (payload.length >= _isolateCharThreshold) {
      return compute(_decodeRowsIsolate, payload);
    }
    return _decodeRowsIsolate(payload);
  }

  AssetCategory? _categoryFromName(String? name) {
    for (final category in AssetCategory.values) {
      if (category.name == name) return category;
    }
    return null;
  }
}

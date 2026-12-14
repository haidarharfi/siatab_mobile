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
    final result = await db.query(
      _table,
      columns: ['payload'],
      where: 'scope = ? AND category = ?',
      whereArgs: [scope, category.name],
      limit: 1,
    );
    if (result.isEmpty) return const [];
    return _decodeRows(result.first['payload'] as String?);
  }

  Future<Map<AssetCategory, List<Map<String, dynamic>>>> readAll(
    String scope,
  ) async {
    final db = await _database.database;
    final result = await db.query(
      _table,
      columns: ['category', 'payload'],
      where: 'scope = ?',
      whereArgs: [scope],
    );
    final rows = <AssetCategory, List<Map<String, dynamic>>>{};
    for (final row in result) {
      final category = _categoryFromName(row['category'] as String?);
      if (category == null) continue;
      rows[category] = await _decodeRows(row['payload'] as String?);
    }
    return rows;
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

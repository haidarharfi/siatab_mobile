import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Database SQLite lokal untuk cache data baca. Tidak digunakan untuk antrean
/// tulis; write API belum tersedia di backend.
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  static const _fileName = 'siatab_cache.db';
  static const _version = 1;

  Database? _db;
  DatabaseFactory? _factory;
  String? _pathOverride;

  Future<Database> get database async => _db ??= await _open();

  /// Dipakai test (in-memory) atau bila perlu path/factory khusus.
  Future<void> configure({DatabaseFactory? factory, String? path}) async {
    if (_db != null) {
      await _db!.close();
      _db = null;
    }
    _factory = factory;
    _pathOverride = path;
  }

  Future<Database> _open() async {
    final factory = _factory ?? databaseFactory;
    final path = _pathOverride ?? p.join(await getDatabasesPath(), _fileName);
    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _version,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE asset_cache (
              scope TEXT NOT NULL,
              category TEXT NOT NULL,
              payload TEXT NOT NULL,
              updated_at INTEGER NOT NULL,
              PRIMARY KEY (scope, category)
            )
          ''');
        },
      ),
    );
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}

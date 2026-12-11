import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:siatab_mobile/data/local/app_database.dart';
import 'package:siatab_mobile/data/local/asset_local_store.dart';
import 'package:siatab_mobile/models/water_asset.dart';

void main() {
  late AssetLocalStore store;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    await AppDatabase.instance.configure(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    store = AssetLocalStore(AppDatabase.instance);
  });

  tearDown(() async {
    await AppDatabase.instance.close();
  });

  test('saves and reads category rows per scope', () async {
    final rows = [
      {'id': 1, 'nama_sumur': 'Sumur A', 'lat': '-6.1'},
      {'id': 2, 'nama_sumur': 'Sumur B', 'lat': '-6.2'},
    ];

    await store.saveCategory('public', AssetCategory.sumur, rows);

    final read = await store.readCategory('public', AssetCategory.sumur);
    expect(read, hasLength(2));
    expect(read.first['nama_sumur'], 'Sumur A');

    final other = await store.readCategory(
      'user:test@example.com',
      AssetCategory.sumur,
    );
    expect(other, isEmpty);

    final updated = await store.lastUpdated('public');
    expect(updated, isNotNull);
  });

  test(
    'readAll returns saved categories and clearScope removes them',
    () async {
      await store.saveCategory('public', AssetCategory.sumur, [
        {'id': 1},
      ]);
      await store.saveCategory('public', AssetCategory.mataAir, [
        {'id': 2},
      ]);

      final all = await store.readAll('public');
      expect(all[AssetCategory.sumur], hasLength(1));
      expect(all[AssetCategory.mataAir], hasLength(1));

      await store.clearScope('public');
      expect(await store.readAll('public'), isEmpty);
      expect(await store.lastUpdated('public'), isNull);
    },
  );

  test('ignores malformed cached payload', () async {
    await store.saveCategory('public', AssetCategory.sumur, [
      {'id': 1},
    ]);
    final db = await AppDatabase.instance.database;
    await db.update(
      'asset_cache',
      {'payload': 'not-json'},
      where: 'scope = ? AND category = ?',
      whereArgs: ['public', AssetCategory.sumur.name],
    );

    expect(await store.readCategory('public', AssetCategory.sumur), isEmpty);
  });
}

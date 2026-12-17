import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siatab_mobile/data/api_client.dart';
import 'package:siatab_mobile/data/auth_service.dart';
import 'package:siatab_mobile/data/local/app_database.dart';
import 'package:siatab_mobile/data/local/asset_local_store.dart';
import 'package:siatab_mobile/data/network/network_status_service.dart';
import 'package:siatab_mobile/data/public_asset_api_client.dart';
import 'package:siatab_mobile/data/public_map_token_service.dart';
import 'package:siatab_mobile/data/water_asset_repository.dart';
import 'package:siatab_mobile/features/admin/data/balai_detail_screen.dart';
import 'package:siatab_mobile/features/admin/data/data_list_screen.dart';
import 'package:siatab_mobile/features/shell/shell_controller.dart';
import 'package:siatab_mobile/models/water_asset.dart';

class _FakeApiClient extends ApiClient {
  _FakeApiClient(super.authService);

  final List<String> requestedPaths = [];

  @override
  Future<ApiPage> getPaginated(
    String path, {
    int limit = 100,
    int page = 1,
  }) async {
    requestedPaths.add(path);
    return const ApiPage(data: [], currentPage: 1, totalPages: 1);
  }
}

class _FakePublicAssetApiClient extends PublicAssetApiClient {
  _FakePublicAssetApiClient() : super(PublicMapTokenService());

  final List<AssetCategory> requestedCategories = [];
  Map<AssetCategory, List<Map<String, dynamic>>> stubRows = {};

  @override
  Future<PublicAssetPage> fetchPage(
    AssetCategory category, {
    required int skip,
    int take = PublicAssetApiClient.pageSize,
    bool includeTotalCount = false,
    bool retrying = false,
  }) async {
    requestedCategories.add(category);
    return PublicAssetPage(data: stubRows[category] ?? const [], totalCount: 0);
  }
}

class _FakeNetworkStatusService extends ChangeNotifier
    implements NetworkStatusService {
  _FakeNetworkStatusService({this.online = true});

  bool online;

  @override
  bool get isOnline => online;

  @override
  bool get isChecking => false;

  @override
  bool get isInitialized => true;

  @override
  Future<bool> checkNow() async => online;

  @override
  Future<bool> refresh() async => online;

  @override
  void markOffline() {
    online = false;
    notifyListeners();
  }

  @override
  void markOnline() {
    online = true;
    notifyListeners();
  }
}

class _InMemoryLocalStore extends AssetLocalStore {
  _InMemoryLocalStore() : super(AppDatabase.instance);

  final Map<AssetCategory, List<Map<String, dynamic>>> saved = {};

  @override
  Future<Map<AssetCategory, List<Map<String, dynamic>>>> readAll(
    String scope,
  ) async => saved;

  @override
  Future<void> saveCategory(
    String scope,
    AssetCategory category,
    List<Map<String, dynamic>> rows,
  ) async {
    saved[category] = rows;
  }

  @override
  Future<DateTime?> lastUpdated(String scope) async => null;
}

void main() {
  test('All categories including Embung are fetched remotely', () {
    for (final category in AssetCategory.values) {
      expect(category.supportsRemote, isTrue);
      expect(category.supportsPublic, isTrue);
    }
    expect(AssetCategory.embung.apiPath, '/api/v2/private/embung');
    expect(AssetCategory.embung.publicApiPath, '/api/public/embung');
  });

  test('WaterAsset.fromEmbung parses embung table columns', () {
    final asset = WaterAsset.fromEmbung({
      'id': 1,
      'wrdc_id': '06.05.19010500002',
      'nama_infrastruktur': 'Pematang Kasih',
      'latitude': -4.83822141,
      'longitude': 104.69845317,
      'status_operasi': 'Beroperasi',
      'volume_infrastruktur_desain_m3': '100000',
      'provinsi': 'LAMPUNG',
      'kota_kabupaten': 'LAMPUNG UTARA',
      'kecamatan': 'ABUNG BARAT',
      'kelurahan': 'PEMATANG KASIH',
      'balai': {'id': 14, 'nama': 'BBWS MESUJI SEKAMPUNG'},
    });

    expect(asset.name, 'Pematang Kasih');
    expect(asset.lat, closeTo(-4.83822141, 1e-9));
    expect(asset.lng, closeTo(104.69845317, 1e-9));
    expect(asset.provinsi, 'LAMPUNG');
    expect(asset.kota, 'LAMPUNG UTARA');
    expect(asset.kecamatan, 'ABUNG BARAT');
    expect(asset.kelurahan, 'PEMATANG KASIH');
    expect(asset.balai, 'BBWS MESUJI SEKAMPUNG');
    expect(asset.kodeIntegrasi, '06.05.19010500002');
    expect(asset.volumeM3, 100000);
  });

  test('WaterAsset.fromSumur parses public payload without debit_pompa', () {
    final asset = WaterAsset.fromSumur({
      'id': 1,
      'nama_sumur': 'TW 195',
      'lat': '-7.193252',
      'lng': '111.531644',
      'status_operasi': 'Operasi',
      'debit_andalan': '27',
      'debit_awal': '27',
      'manfaat_luas_di_awal': '10.5',
      'manfaat_luas_di_saat_ini': '26.1',
      'verify_status': 'terverifikasi',
      'verify_note': jsonEncode([
        {'id': '1', 'text': 'catatan'},
      ]),
      'nm_balai': 'BBWS BENGAWAN SOLO',
    });

    expect(asset.debit, 27);
    expect(asset.debitPompa, 27);
    expect(asset.luasLayananAwal, 10.5);
    expect(asset.luasLayananSaatIni, 26.1);
    expect(asset.verifyNoteCount, 1);
    expect(asset.balai, 'BBWS BENGAWAN SOLO');
  });

  test(
    'WaterAssetRepository fetches Embung from the public endpoint when logged in',
    () async {
      SharedPreferences.setMockInitialValues({
        'siatab_access_token': 'token',
        'siatab_token_expiry': DateTime.now()
            .add(const Duration(hours: 1))
            .toIso8601String(),
        'siatab_session': jsonEncode({
          'role': 'admin',
          'name': 'Admin',
          'email': 'admin@example.com',
        }),
      });
      final auth = AuthService();
      await auth.restoreSession();

      final api = _FakeApiClient(auth);
      final publicApi = _FakePublicAssetApiClient()
        ..stubRows[AssetCategory.embung] = [
          {
            'id': 7,
            'nama_infrastruktur': 'Embung 1',
            'latitude': -7.1,
            'longitude': 110.1,
            'nm_balai': 'BWS X',
          },
        ];
      final store = _InMemoryLocalStore();
      final network = _FakeNetworkStatusService(online: true);
      final repo = WaterAssetRepository(api, publicApi, auth, store, network);

      await repo.loadInitial();

      // Embung belum punya endpoint privat terdokumentasi → lewat publik.
      expect(publicApi.requestedCategories, contains(AssetCategory.embung));
      expect(api.requestedPaths, isNot(contains(AssetCategory.embung.apiPath)));
      expect(repo.loadedCountOf(AssetCategory.embung), 1);
      expect(repo.isCategoryLoading(AssetCategory.embung), isFalse);
      repo.dispose();
    },
  );

  test('Operator only sees Embung of their own balai', () async {
    SharedPreferences.setMockInitialValues({
      'siatab_access_token': 'token',
      'siatab_token_expiry': DateTime.now()
          .add(const Duration(hours: 1))
          .toIso8601String(),
      'siatab_session': jsonEncode({
        'role': 'operator',
        'name': 'Operator A',
        'email': 'op@example.com',
        'balai_nama': 'BWS X',
      }),
    });
    final auth = AuthService();
    await auth.restoreSession();

    final api = _FakeApiClient(auth);
    final publicApi = _FakePublicAssetApiClient()
      ..stubRows[AssetCategory.embung] = [
        {'id': 1, 'nama_infrastruktur': 'Embung X', 'nm_balai': 'BWS X'},
        {'id': 2, 'nama_infrastruktur': 'Embung Y', 'nm_balai': 'BWS Y'},
      ];
    final repo = WaterAssetRepository(
      api,
      publicApi,
      auth,
      _InMemoryLocalStore(),
      _FakeNetworkStatusService(online: true),
    );

    await repo.loadInitial();

    expect(repo.loadedCountOf(AssetCategory.embung), 1);
    expect(repo.assetsOf(AssetCategory.embung).single.name, 'Embung X');
    repo.dispose();
  });

  test(
    'WaterAssetRepository uses download-once local cache and only re-fetches on manual refresh',
    () async {
      SharedPreferences.setMockInitialValues({});
      final auth = AuthService();
      await auth.restoreSession();

      final api = _FakeApiClient(auth);
      final publicApi = _FakePublicAssetApiClient()
        ..stubRows[AssetCategory.sumur] = [
          {'id': 1, 'nama_sumur': 'Sumur 1', 'nm_balai': 'BWS X'},
        ];
      final store = _InMemoryLocalStore();
      final network = _FakeNetworkStatusService(online: true);
      final repo = WaterAssetRepository(api, publicApi, auth, store, network);

      // Initial launch downloads once when cache is empty.
      await repo.loadInitial();
      final firstCount = publicApi.requestedCategories.length;
      expect(firstCount, greaterThan(0));
      expect(repo.loadedCountOf(AssetCategory.sumur), 1);

      // Subsequent loadInitial() skips API because local cache is populated.
      await repo.loadInitial();
      expect(publicApi.requestedCategories.length, firstCount);

      // Manual refresh forces re-download.
      await repo.refresh();
      expect(publicApi.requestedCategories.length, greaterThan(firstCount));

      repo.dispose();
    },
  );

  testWidgets(
    'DataListScreen shows 5 category cards after initial load with operator filtering',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'siatab_access_token': 'token',
        'siatab_token_expiry': DateTime.now()
            .add(const Duration(hours: 1))
            .toIso8601String(),
        'siatab_session': jsonEncode({
          'role': 'operator',
          'name': 'Operator A',
          'email': 'op@example.com',
          'balai_nama': 'BWS X',
        }),
      });
      final auth = AuthService();
      await auth.restoreSession();

      final api = _FakeApiClient(auth);
      final publicApi = _FakePublicAssetApiClient();
      final store = _InMemoryLocalStore()
        ..saved[AssetCategory.sumur] = [
          {'id': 1, 'nama_sumur': 'Sumur 1', 'nm_balai': 'BWS X'},
          {'id': 2, 'nama_sumur': 'Sumur 2', 'nm_balai': 'BWS Y'},
        ]
        ..saved[AssetCategory.mataAir] = [
          {'id': 3, 'nama_objek': 'MA 1', 'nm_balai': 'BWS X'},
        ]
        ..saved[AssetCategory.pahAbsah] = [
          {'id': 4, 'nama_objek': 'PAH 1', 'nm_balai': 'BWS X'},
          {'id': 5, 'nama_objek': 'PAH 2', 'nm_balai': 'BWS X'},
        ]
        ..saved[AssetCategory.intakeSungai] = [
          {'id': 6, 'nama_objek': 'Intake 1', 'nm_balai': 'BWS Y'},
        ];
      final network = _FakeNetworkStatusService(online: false);
      final repo = WaterAssetRepository(api, publicApi, auth, store, network);

      await repo.loadInitial();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthService>.value(value: auth),
            ChangeNotifierProvider<WaterAssetRepository>.value(value: repo),
            ChangeNotifierProvider<ShellController>(
              create: (_) => ShellController(),
            ),
          ],
          child: const MaterialApp(home: DataListScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sumur'), findsOneWidget);
      expect(find.text('Mata Air'), findsOneWidget);
      expect(find.text('PAH-ABSAH'), findsOneWidget);
      expect(find.text('Intake Sungai'), findsOneWidget);
      expect(find.text('Embung'), findsOneWidget);

      // Operator BWS X sees 1 Sumur, 1 Mata Air, 2 PAH-ABSAH, 0 Intake Sungai, 0 Embung.
      expect(find.text('2'), findsOneWidget);
      expect(find.text('1'), findsNWidgets(2));
      expect(find.text('0'), findsNWidgets(2));

      // _BalaiCard shows total infrastruktur only (no beroperasi / JIAT pills).
      expect(find.text('4 infrastruktur'), findsOneWidget);
      expect(find.textContaining('beroperasi'), findsNothing);
      expect(find.textContaining('JIAT'), findsNothing);

      repo.dispose();
    },
  );

  testWidgets(
    'BalaiDetailScreen supports multi-select Sebaran Infrastruktur and dynamic Rincian cards',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = AuthService();
      await auth.restoreSession();

      final api = _FakeApiClient(auth);
      final publicApi = _FakePublicAssetApiClient();
      final store = _InMemoryLocalStore()
        ..saved[AssetCategory.sumur] = [
          {
            'id': 1,
            'nama_sumur': 'Sumur Satu',
            'nm_balai': 'BWS X',
            'fungsi_sumur': 'JIAT',
            'status_operasi': 'Operasi',
          },
        ]
        ..saved[AssetCategory.mataAir] = [
          {
            'id': 2,
            'nama_objek': 'Mata Air Dua',
            'nm_balai': 'BWS X',
            'manfaat_debit': '12',
            'manfaat_jiwa': 350,
            'status_operasi': 'Operasi',
          },
        ]
        ..saved[AssetCategory.intakeSungai] = [
          {
            'id': 3,
            'nama_objek': 'Intake Tiga',
            'nm_balai': 'BWS X',
            'status_operasi': 'Operasi',
          },
        ];
      final network = _FakeNetworkStatusService(online: false);
      final repo = WaterAssetRepository(api, publicApi, auth, store, network);
      await repo.loadInitial();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthService>.value(value: auth),
            ChangeNotifierProvider<WaterAssetRepository>.value(value: repo),
            ChangeNotifierProvider<ShellController>(
              create: (_) => ShellController(),
            ),
          ],
          child: const MaterialApp(home: BalaiDetailScreen(balaiName: 'BWS X')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sebaran Infrastruktur'), findsOneWidget);
      expect(find.text('Sebaran Kategori'), findsNothing);
      expect(find.text('3 aset'), findsOneWidget);

      final outerScroll = find.byType(Scrollable).first;

      // Select Mata Air -> shows Rincian Mata Air and filters Daftar Aset.
      await tester.tap(find.text('Mata Air'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Rincian Mata Air'),
        200,
        scrollable: outerScroll,
      );
      expect(find.text('Rincian Mata Air'), findsOneWidget);
      expect(find.text('Rincian Sumur'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Mata Air Dua'),
        200,
        scrollable: outerScroll,
      );
      expect(find.text('Mata Air Dua'), findsOneWidget);
      expect(find.text('Sumur Satu'), findsNothing);

      // Multi-select Sumur as well -> shows both Rincian Sumur and Rincian Mata Air.
      await tester.scrollUntilVisible(
        find.text('Sebaran Infrastruktur'),
        -200,
        scrollable: outerScroll,
      );
      await tester.ensureVisible(find.text('Sumur'));
      await tester.tap(find.text('Sumur'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Rincian Sumur'),
        200,
        scrollable: outerScroll,
      );
      expect(find.text('Rincian Sumur'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Rincian Mata Air'),
        200,
        scrollable: outerScroll,
      );
      expect(find.text('Rincian Mata Air'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Mata Air Dua'),
        200,
        scrollable: outerScroll,
      );
      expect(find.text('Sumur Satu'), findsOneWidget);
      expect(find.text('Mata Air Dua'), findsOneWidget);
      expect(find.text('Intake Tiga'), findsNothing);

      // Reset selection -> restores all 3 assets.
      await tester.scrollUntilVisible(
        find.text('Reset (2)'),
        -200,
        scrollable: outerScroll,
      );
      await tester.ensureVisible(find.text('Reset (2)'));
      await tester.tap(find.text('Reset (2)'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Intake Tiga'),
        200,
        scrollable: outerScroll,
      );
      expect(find.text('Intake Tiga'), findsOneWidget);

      repo.dispose();
    },
  );
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siatab_mobile/core/shared/asset_detail_sheet.dart';
import 'package:siatab_mobile/core/utils/number_formatters.dart';
import 'package:siatab_mobile/data/api_client.dart';
import 'package:siatab_mobile/data/auth_service.dart';
import 'package:siatab_mobile/data/gems_api_client.dart';
import 'package:siatab_mobile/data/gems_favorites_store.dart';
import 'package:siatab_mobile/data/local/app_database.dart';
import 'package:siatab_mobile/data/local/asset_local_store.dart';
import 'package:siatab_mobile/data/map_theme_api_client.dart';
import 'package:siatab_mobile/data/network/network_status_service.dart';
import 'package:siatab_mobile/data/public_asset_api_client.dart';
import 'package:siatab_mobile/data/public_map_token_service.dart';
import 'package:siatab_mobile/data/water_asset_repository.dart';
import 'package:siatab_mobile/features/admin/data/data_list_screen.dart';
import 'package:siatab_mobile/features/admin/map/map_geo_service.dart';
import 'package:siatab_mobile/features/admin/map/map_overlays.dart';
import 'package:siatab_mobile/features/admin/map/map_screen.dart';
import 'package:siatab_mobile/features/shell/main_shell.dart';
import 'package:siatab_mobile/features/shell/shell_controller.dart';
import 'package:siatab_mobile/models/water_asset.dart';

class _FakeApiClient extends ApiClient {
  _FakeApiClient(super.authService);

  @override
  Future<ApiPage> getPaginated(
    String path, {
    int limit = 100,
    int page = 1,
  }) async => const ApiPage(data: [], currentPage: 1, totalPages: 1);
}

class _FakePublicAssetApiClient extends PublicAssetApiClient {
  _FakePublicAssetApiClient() : super(PublicMapTokenService());

  @override
  Future<PublicAssetPage> fetchPage(
    AssetCategory category, {
    required int skip,
    int take = PublicAssetApiClient.pageSize,
    bool includeTotalCount = false,
    bool retrying = false,
    String? bearerToken,
  }) async => const PublicAssetPage(data: [], totalCount: 0);
}

class _FakeNetworkStatusService extends ChangeNotifier
    implements NetworkStatusService {
  @override
  bool get isOnline => false;

  @override
  bool get isChecking => false;

  @override
  bool get isInitialized => true;

  @override
  Future<bool> checkNow() async => false;

  @override
  Future<bool> refresh() async => false;

  @override
  void markOffline() {}

  @override
  void markOnline() {}
}

class _InMemoryLocalStore extends AssetLocalStore {
  _InMemoryLocalStore() : super(AppDatabase.instance);

  final Map<AssetCategory, List<Map<String, dynamic>>> saved = {};

  @override
  Future<Map<AssetCategory, List<Map<String, dynamic>>>> readAll(
    String scope,
  ) async => saved;

  @override
  Future<DateTime?> lastUpdated(String scope) async => null;
}

class _FakeMapThemeApiClient extends MapThemeApiClient {
  _FakeMapThemeApiClient() : super(PublicMapTokenService());
}

class _FakeGemsApiClient extends GemsApiClient {
  _FakeGemsApiClient() : super(PublicMapTokenService());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter.baseflow.com/geolocator'),
          (call) async => false,
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter.baseflow.com/geolocator'),
          null,
        );
  });

  test('NumberFormatters formats thousand separators and distances', () {
    expect(NumberFormatters.formatInt(10959), '10.959');
    expect(NumberFormatters.formatInt(1117), '1.117');
    expect(NumberFormatters.formatDecimal(1234.5), '1.234,5');
    expect(NumberFormatters.formatDistance(450), '450 m');
    expect(NumberFormatters.formatDistance(1500), '1,5 km');
    expect(NumberFormatters.formatPercent(3, 4), '75%');
  });

  test(
    'MapGeoService finds nearby assets sorted by distance and builds circle/route',
    () {
      const center = WaterAsset(
        id: 'sumur-1',
        category: AssetCategory.sumur,
        name: 'Sumur Pusat',
        lat: -7.5000,
        lng: 110.8000,
        statusOperasi: 'Operasi',
      );
      const near450 = WaterAsset(
        id: 'sumur-2',
        category: AssetCategory.sumur,
        name: 'Sumur Bor JIAT-04',
        lat: -7.5035,
        lng: 110.8020,
        statusOperasi: 'Operasi',
      );
      const medium2km = WaterAsset(
        id: 'mataAir-1',
        category: AssetCategory.mataAir,
        name: 'Mata Air Dekat',
        lat: -7.5180,
        lng: 110.8000,
        statusOperasi: 'Operasi',
      );
      const far10km = WaterAsset(
        id: 'intake-1',
        category: AssetCategory.intakeSungai,
        name: 'Intake Jauh',
        lat: -7.6000,
        lng: 110.8000,
        statusOperasi: 'Operasi',
      );

      final assets = [center, far10km, medium2km, near450];
      final within1Km = MapGeoService.findNearbyAssetsFromPoint(
        const LatLng(-7.5000, 110.8000),
        assets,
        radiusKm: 1,
        excludeAssetId: center.id,
      );
      expect(within1Km.map((m) => m.asset.id), ['sumur-2']);

      final within3Km = MapGeoService.findNearbyAssetsFromPoint(
        const LatLng(-7.5000, 110.8000),
        assets,
        radiusKm: 3,
        excludeAssetId: center.id,
      );
      expect(within3Km.map((m) => m.asset.id), ['sumur-2', 'mataAir-1']);
      expect(
        within3Km.first.distanceMeters < within3Km.last.distanceMeters,
        isTrue,
      );

      final circle = MapGeoService.buildGeodesicCircle(
        const LatLng(-7.5, 110.8),
        1000,
      );
      expect(circle.length, 73);

      final route = MapGeoService.buildSimulatedRoute(
        const LatLng(-7.52, 110.78),
        center,
      );
      expect(route.points.length, greaterThan(2));
      expect(route.durationMinutes, greaterThanOrEqualTo(1));
      expect(route.distanceKm, greaterThan(0));
      expect(route.steps.length, 4);
      expect(route.isSimulated, isTrue);
    },
  );

  testWidgets(
    'MainShell bottom nav adapts dynamically across Guest, Operator, Admin, and Pengawas',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = AuthService();
      await auth.restoreSession();

      final store = _InMemoryLocalStore()
        ..saved[AssetCategory.sumur] = [
          {'id': 1, 'nama_sumur': 'Sumur 1', 'nm_balai': 'BWS Test'},
        ];
      final repo = WaterAssetRepository(
        _FakeApiClient(auth),
        _FakePublicAssetApiClient(),
        auth,
        store,
        _FakeNetworkStatusService(),
      );
      await repo.loadInitial();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthService>.value(value: auth),
            ChangeNotifierProvider<WaterAssetRepository>.value(value: repo),
            ChangeNotifierProvider<ShellController>(
              create: (_) => ShellController(),
            ),
            Provider<MapThemeApiClient>.value(value: _FakeMapThemeApiClient()),
            Provider<GemsApiClient>.value(value: _FakeGemsApiClient()),
            ChangeNotifierProvider<GemsFavoritesStore>(
              create: (_) => GemsFavoritesStore(),
            ),
          ],
          child: const MaterialApp(home: MainShell()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Guest state: Peta, Infrastruktur ATAB, Login (Tata Kelola Data hidden).
      expect(find.text('Peta'), findsOneWidget);
      expect(find.text('Infrastruktur ATAB'), findsOneWidget);
      expect(find.text('Login'), findsOneWidget);
      expect(find.text('Tata Kelola Data'), findsNothing);

      // Switch to Operator via quick preview state.
      auth.setPreviewRole(AuthPreviewRole.operator);
      await tester.pump();
      expect(find.text('Tata Kelola Data'), findsOneWidget);
      expect(find.text('Operator'), findsAtLeastNWidgets(1));
      expect(find.text('Login'), findsNothing);

      // Switch to Pengawas.
      auth.setPreviewRole(AuthPreviewRole.pengawas);
      await tester.pump();
      expect(find.text('Tata Kelola Data'), findsOneWidget);
      expect(find.text('Pengawas'), findsAtLeastNWidgets(1));

      // Switch to Admin.
      auth.setPreviewRole(AuthPreviewRole.admin);
      await tester.pump();
      expect(find.text('Admin'), findsAtLeastNWidgets(1));

      // Switch back to Guest -> Tata Kelola Data hides and Login returns.
      auth.setPreviewRole(AuthPreviewRole.guest);
      await tester.pump();
      expect(find.text('Tata Kelola Data'), findsNothing);
      expect(find.text('Login'), findsOneWidget);

      // Tapping Login opens LoginScreen.
      await tester.tap(find.text('Login'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Masuk ke Akun'), findsOneWidget);

      // Drain timers from MapScreen / LoginScreen cleanly.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 6));
      repo.dispose();
    },
  );

  testWidgets(
    'DataListScreen & BalaiDetailScreen render GovTech cards, hero progress, and 3-column bento units',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = AuthService();
      await auth.restoreSession();

      final store = _InMemoryLocalStore()
        ..saved[AssetCategory.sumur] = [
          {
            'id': 1,
            'nama_sumur': 'Sumur Bor A',
            'nm_balai': 'BBWS Bengawan Solo',
            'status_operasi': 'Operasi',
            'debit_pompa': '25',
            'manfaat_luas_di_awal': '12',
            'manfaat_luas_di_saat_ini': '15.5',
            'fungsi_sumur': 'JIAT',
          },
        ]
        ..saved[AssetCategory.mataAir] = [
          {
            'id': 2,
            'nama_objek': 'Mata Air B',
            'nm_balai': 'BBWS Bengawan Solo',
            'status_operasi': 'Tidak Operasi',
            'manfaat_debit': '18',
          },
        ];
      final repo = WaterAssetRepository(
        _FakeApiClient(auth),
        _FakePublicAssetApiClient(),
        auth,
        store,
        _FakeNetworkStatusService(),
      );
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

      expect(find.text('Infrastruktur ATAB • Publik'), findsOneWidget);
      expect(find.text('Lihat Detail →'), findsOneWidget);

      // Navigate into BalaiDetailScreen.
      await tester.tap(find.text('Lihat Detail →'));
      await tester.pumpAndSettle();

      expect(find.text('Ringkasan Status'), findsOneWidget);
      expect(find.text('Aktif'), findsWidgets);
      expect(find.text('Belum Aktif'), findsWidgets);
      expect(find.text('50%'), findsNWidgets(2));
      expect(find.text('L/dtk'), findsWidgets);
      expect(find.text('Ha'), findsWidgets);

      repo.dispose();
    },
  );

  testWidgets(
    'AssetDetailSheet shows distance, Rute & Detail toggle, and NearbyAssetsCarousel formats user distance',
    (tester) async {
      var routeTapped = false;
      const asset = WaterAsset(
        id: 'sumur-9',
        category: AssetCategory.sumur,
        name: 'Sumur Bor SB-112',
        kodeSumur: 'SB-112',
        lat: -7.5,
        lng: 110.8,
        statusOperasi: 'Operasi',
        debitPompa: 12.5,
        luasLayananSaatIni: 24,
        kelurahan: 'Gondang',
        kecamatan: 'Sragen',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  FilledButton(
                    onPressed: () {
                      showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => AssetDetailSheet(
                          asset: asset,
                          distanceMeters: 1400,
                          expandedInitially: false,
                          onNavigate: () => routeTapped = true,
                        ),
                      );
                    },
                    child: const Text('Buka Sheet'),
                  ),
                  NearbyAssetsCarousel(
                    matches: const [
                      NearbyAssetMatch(asset: asset, distanceMeters: 320),
                    ],
                    radiusKm: 3,
                    onSelect: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(
        find.text('Sumur Bor SB-112 • 320 m dari lokasi Anda'),
        findsOneWidget,
      );

      await tester.tap(find.text('Buka Sheet'));
      await tester.pumpAndSettle();

      expect(find.text('Kode: SB-112'), findsOneWidget);
      expect(find.text('1,4 km'), findsOneWidget);
      expect(find.text('12,5 L/dtk'), findsOneWidget);
      expect(find.text('24 Ha'), findsOneWidget);
      expect(find.text('Rute'), findsOneWidget);
      expect(find.text('Detail'), findsOneWidget);

      // Tap Detail to expand full metadata in-place.
      await tester.tap(find.text('Detail'));
      await tester.pumpAndSettle();
      expect(find.text('Gondang, Sragen'), findsOneWidget);

      // Tap Rute -> dismisses sheet and triggers routing callback.
      await tester.tap(find.text('Rute'));
      await tester.pumpAndSettle();
      expect(routeTapped, isTrue);
    },
  );

  testWidgets(
    'MapScreen Cari Terdekat centers on user location, draws CircleLayer, and opens Rute flow',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = AuthService();
      await auth.restoreSession();

      final store = _InMemoryLocalStore()
        ..saved[AssetCategory.sumur] = [
          {
            'id': 10,
            'nama_sumur': 'Sumur Bor JIAT-04',
            'kode_sumur': 'JIAT-04',
            'lat': '-7.5000',
            'lng': '110.8000',
            'status_operasi': 'Operasi',
            'debit_pompa': '15',
            'nm_balai': 'BBWS Bengawan Solo',
          },
        ];
      final repo = WaterAssetRepository(
        _FakeApiClient(auth),
        _FakePublicAssetApiClient(),
        auth,
        store,
        _FakeNetworkStatusService(),
      );
      await repo.loadInitial();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthService>.value(value: auth),
            ChangeNotifierProvider<WaterAssetRepository>.value(value: repo),
            ChangeNotifierProvider<ShellController>(
              create: (_) => ShellController(),
            ),
            Provider<MapThemeApiClient>.value(value: _FakeMapThemeApiClient()),
            Provider<GemsApiClient>.value(value: _FakeGemsApiClient()),
            ChangeNotifierProvider<GemsFavoritesStore>(
              create: (_) => GemsFavoritesStore(),
            ),
          ],
          child: const MaterialApp(home: MapScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Floating Cari Terdekat pill is visible on MapScreen.
      expect(find.text('Cari Terdekat'), findsOneWidget);

      await tester.tap(find.text('Cari Terdekat'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Infrastruktur Terdekat'), findsOneWidget);
      expect(find.text('1 km'), findsOneWidget);
      expect(find.text('3 km'), findsOneWidget);
      expect(find.text('5 km'), findsOneWidget);
      expect(find.text('10 km'), findsOneWidget);
      expect(find.byType(CircleLayer), findsOneWidget);
      expect(find.textContaining('Sumur Bor JIAT-04 •'), findsOneWidget);

      // Resize radius to 5 km.
      await tester.tap(find.text('5 km'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.text('1 aset dalam radius 5 km dari lokasi Anda'),
        findsOneWidget,
      );

      // Resize radius to 10 km.
      await tester.tap(find.text('10 km'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.textContaining('dalam radius 10 km dari lokasi Anda'),
        findsOneWidget,
      );

      // Tap nearby card -> opens AssetDetailSheet with Rute & Detail.
      await tester.tap(find.textContaining('Sumur Bor JIAT-04 •').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Rute'), findsOneWidget);
      expect(find.text('Detail'), findsOneWidget);

      // Tap Rute -> computes route and shows RouteSummaryCard with Mulai Navigasi.
      await tester.tap(find.text('Rute'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Mulai Navigasi'), findsOneWidget);
      expect(find.text('Google Maps'), findsOneWidget);

      // Clean up timers cleanly.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 6));
      repo.dispose();
    },
  );

  testWidgets(
    'MapScreen Basemap picker switches between Standar, Satelit, and Topografi',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = AuthService();
      await auth.restoreSession();

      final repo = WaterAssetRepository(
        _FakeApiClient(auth),
        _FakePublicAssetApiClient(),
        auth,
        _InMemoryLocalStore(),
        _FakeNetworkStatusService(),
      );
      await repo.loadInitial();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthService>.value(value: auth),
            ChangeNotifierProvider<WaterAssetRepository>.value(value: repo),
            ChangeNotifierProvider<ShellController>(
              create: (_) => ShellController(),
            ),
            Provider<MapThemeApiClient>.value(value: _FakeMapThemeApiClient()),
            Provider<GemsApiClient>.value(value: _FakeGemsApiClient()),
            ChangeNotifierProvider<GemsFavoritesStore>(
              create: (_) => GemsFavoritesStore(),
            ),
          ],
          child: const MaterialApp(home: MapScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Default basemap is satellite.
      expect(find.byKey(const ValueKey('basemap-satellite')), findsOneWidget);

      // Expand map tools and tap the basemap layer button.
      await tester.tap(find.byIcon(Icons.chevron_left_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.satellite_alt_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Jenis Peta Dasar'), findsOneWidget);
      expect(find.text('Standar'), findsOneWidget);
      expect(find.text('Satelit'), findsOneWidget);
      expect(find.text('Topografi'), findsOneWidget);

      // Satelit is selected by default -> label toggle is already visible.
      expect(find.text('Label Wilayah & Jalan'), findsOneWidget);

      // Switch to Standar -> label toggle hides and TileLayer updates.
      await tester.tap(find.text('Standar'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('basemap-street')), findsOneWidget);
      expect(find.text('Label Wilayah & Jalan'), findsNothing);

      // Switch back to Satelit -> reveals Label Wilayah & Jalan toggle.
      await tester.tap(find.text('Satelit'));
      await tester.pumpAndSettle();
      expect(find.text('Label Wilayah & Jalan'), findsOneWidget);
      expect(find.byKey(const ValueKey('basemap-satellite')), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 6));
      repo.dispose();
    },
  );

  testWidgets(
    'WaterAssetRepository parses 10,000+ rows in isolate and BalaiDetailScreen lazily renders chunked items',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final auth = AuthService();
      await auth.restoreSession();

      final largeRows = List<Map<String, dynamic>>.generate(
        10050,
        (i) => {
          'id': i + 1,
          'nama_sumur': 'Sumur Besar #$i',
          'lat': '-7.${(i % 9) + 1}',
          'lng': '110.${(i % 9) + 1}',
          'status_operasi': i.isEven ? 'Operasi' : 'Tidak Operasi',
          'nm_balai': 'BBWS Besar',
        },
      );

      final store = _InMemoryLocalStore()
        ..saved[AssetCategory.sumur] = largeRows;
      final repo = WaterAssetRepository(
        _FakeApiClient(auth),
        _FakePublicAssetApiClient(),
        auth,
        store,
        _FakeNetworkStatusService(),
      );

      await tester.runAsync(() => repo.loadInitial());
      expect(repo.loadedCountOf(AssetCategory.sumur), 10050);
      expect(repo.balaiSummaries.single.total, 10050);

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

      // Verifies Indonesian thousand separator formatting (`10.050`).
      expect(find.text('10.050'), findsOneWidget);
      expect(find.text('10.050 infrastruktur'), findsOneWidget);

      // Open BalaiDetailScreen -> should render lazily without building all 10,050 tiles.
      await tester.tap(find.text('Lihat Detail →'));
      await tester.pumpAndSettle();

      expect(find.text('10.050 aset'), findsOneWidget);
      expect(find.text('5.025'), findsNWidgets(2));

      repo.dispose();
    },
  );
}

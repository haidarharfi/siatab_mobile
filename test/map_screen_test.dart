import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
import 'package:siatab_mobile/features/admin/map/map_screen.dart';
import 'package:siatab_mobile/features/shell/shell_controller.dart';
import 'package:siatab_mobile/models/map_boundary.dart';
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

  final List<String> requestedPaths = [];
  final Map<String, Completer<Map<String, dynamic>>> completers = {};

  @override
  Future<Map<String, dynamic>> fetchGeoJson(
    String path, {
    required List<double> bbox,
  }) {
    requestedPaths.add(path);
    final completer = completers[path];
    if (completer != null) return completer.future;
    return Future.value({'type': 'FeatureCollection', 'features': []});
  }
}

class _FakeGemsApiClient extends GemsApiClient {
  _FakeGemsApiClient() : super(PublicMapTokenService());
}

Future<
  (WaterAssetRepository, AuthService, ShellController, _FakeMapThemeApiClient)
>
_createMapDeps() async {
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

  final store = _InMemoryLocalStore()
    ..saved[AssetCategory.sumur] = [
      {
        'id': 1,
        'nama_sumur': 'Sumur X',
        'lat': '-7.1',
        'lng': '111.5',
        'nm_balai': 'BWS X',
      },
    ]
    ..saved[AssetCategory.mataAir] = [
      {
        'id': 2,
        'nama_objek': 'Mata Air Y',
        'lat': '-6.9',
        'lng': '107.6',
        'nm_balai': 'BWS Y',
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

  return (repo, auth, ShellController(), _FakeMapThemeApiClient());
}

Widget _wrapMap({
  required WaterAssetRepository repo,
  required AuthService auth,
  required ShellController shell,
  required MapThemeApiClient mapThemeClient,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthService>.value(value: auth),
      ChangeNotifierProvider<WaterAssetRepository>.value(value: repo),
      ChangeNotifierProvider<ShellController>.value(value: shell),
      Provider<MapThemeApiClient>.value(value: mapThemeClient),
      Provider<GemsApiClient>.value(value: _FakeGemsApiClient()),
      ChangeNotifierProvider<GemsFavoritesStore>(
        create: (_) => GemsFavoritesStore(),
      ),
    ],
    child: const MaterialApp(home: MapScreen()),
  );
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

  test('ShellController handles BWS request and manual map open', () {
    final shell = ShellController();
    expect(shell.balaiFilter, isNull);

    shell.openMapForBalai('BWS X');
    expect(shell.balaiFilter, 'BWS X');
    expect(shell.mapRequestId, 1);
    expect(shell.manualMapRequestId, 0);

    shell.openMapManual();
    expect(shell.balaiFilter, isNull);
    expect(shell.mapRequestId, 1);
    expect(shell.manualMapRequestId, 1);
  });

  testWidgets(
    'MapScreen hides markers until category or BWS filter is selected',
    (tester) async {
      final (repo, auth, shell, mapTheme) = await _createMapDeps();

      await tester.pumpWidget(
        _wrapMap(
          repo: repo,
          auth: auth,
          shell: shell,
          mapThemeClient: mapTheme,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        find.text('Pilih kategori di atas untuk menampilkan titik di peta'),
        findsOneWidget,
      );
      expect(find.text('Semua'), findsNothing);
      expect(find.byType(FlutterMap), findsOneWidget);
      // Legend is hidden until a category or BWS filter is active.
      expect(find.text('PAH-ABSAH'), findsOneWidget); // only in filter bar
      expect(find.text('Embung'), findsOneWidget); // only in filter bar

      // Select Sumur -> markers + legend appear and hint hides.
      await tester.tap(find.text('Sumur'));
      await tester.pump();
      expect(
        find.text('Pilih kategori di atas untuk menampilkan titik di peta'),
        findsNothing,
      );
      expect(find.text('Sumur'), findsNWidgets(2)); // filter chip + legend row

      // Multi-select: add Mata Air -> both categories stay selected.
      await tester.tap(find.text('Mata Air'));
      await tester.pump();
      expect(find.text('Sumur'), findsNWidgets(2)); // chip + legend
      expect(find.text('Mata Air'), findsNWidgets(2)); // chip + legend

      // Deselect Sumur -> only Mata Air remains selected.
      await tester.tap(find.text('Sumur').first);
      await tester.pump();
      expect(find.text('Sumur'), findsOneWidget);
      expect(find.text('Mata Air'), findsNWidgets(2));

      // Deselect Mata Air -> back to hidden markers and hint reappears.
      await tester.tap(find.text('Mata Air').first);
      await tester.pump();
      expect(find.text('Mata Air'), findsOneWidget);
      expect(
        find.text('Pilih kategori di atas untuk menampilkan titik di peta'),
        findsOneWidget,
      );

      // Trigger BWS filter, verify chip + full legend show, then clear via manual open.
      shell.openMapForBalai('BWS X');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('BWS X'), findsOneWidget);
      expect(find.text('PAH-ABSAH'), findsNWidgets(2)); // chip + legend

      shell.openMapManual();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 950));
      expect(find.text('BWS X'), findsNothing);
      expect(find.text('PAH-ABSAH'), findsOneWidget);

      // Drain 5s category hint timer cleanly.
      await tester.pump(const Duration(seconds: 5));
      repo.dispose();
    },
  );

  testWidgets(
    'MapScreen shows zoom button banner and handles parallel/stale layer fetches',
    (tester) async {
      final (repo, auth, shell, mapTheme) = await _createMapDeps();
      final provCompleter = Completer<Map<String, dynamic>>();
      final wsCompleter = Completer<Map<String, dynamic>>();
      mapTheme.completers[ThematicLayer.provinsi.apiPath] = provCompleter;
      mapTheme.completers[ThematicLayer.ws.apiPath] = wsCompleter;

      await tester.pumpWidget(
        _wrapMap(
          repo: repo,
          auth: auth,
          shell: shell,
          mapThemeClient: mapTheme,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Open tools & layer picker.
      await tester.tap(find.byIcon(Icons.chevron_left_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.layers_rounded));
      await tester.pumpAndSettle();

      // Enable Geologi (minZoom 12) at zoom 5 -> shows zoom hint with button.
      await tester.scrollUntilVisible(
        find.text('Geologi'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Geologi'));
      await tester.pump();

      // Close layer sheet.
      Navigator.of(tester.element(find.text('Geologi'))).pop();
      await tester.pumpAndSettle();

      expect(find.text('Perbesar peta untuk melihat Geologi'), findsOneWidget);
      expect(find.text('Zoom ke level 12'), findsOneWidget);

      // Now turn off Geologi first, then enable Provinsi + WS (minZoom 6) and tap zoom button.
      await tester.tap(find.byIcon(Icons.layers_rounded));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Geologi'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Geologi'));
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('Batas Provinsi'),
        -200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Batas Provinsi'));
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('Wilayah Sungai (WS)'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Wilayah Sungai (WS)'));
      await tester.pump();
      Navigator.of(tester.element(find.text('Batas Provinsi'))).pop();
      await tester.pumpAndSettle();

      // At zoom 5, pending zoom banner is for Batas Provinsi (minZoom 6).
      expect(find.text('Zoom ke level 6'), findsOneWidget);
      await tester.tap(find.text('Zoom ke level 6'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 950));
      // Trigger debounce timer if needed.
      await tester.pump(const Duration(milliseconds: 650));

      // Both Provinsi and WS should have been requested in parallel.
      expect(mapTheme.requestedPaths, contains(ThematicLayer.provinsi.apiPath));
      expect(mapTheme.requestedPaths, contains(ThematicLayer.ws.apiPath));
      expect(find.text('Memuat layer...'), findsOneWidget);

      // Fail Provinsi -> shows single banner error, NOT SnackBar; WS still loading.
      provCompleter.completeError(MapThemeException('Gagal memuat provinsi.'));
      await tester.pump();
      expect(find.text('Gagal memuat provinsi.'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Memuat layer...'), findsOneWidget);

      // Start a newer WS request (simulate zoom in to trigger fresh request token)
      // while older WS completer is still pending, then complete older one first!
      mapTheme.completers.remove(ThematicLayer.provinsi.apiPath);
      final wsCompleter2 = Completer<Map<String, dynamic>>();
      mapTheme.completers[ThematicLayer.ws.apiPath] = wsCompleter2;
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 650));

      // Complete stale WS request -> loading must STILL be visible for wsCompleter2!
      wsCompleter.complete({'type': 'FeatureCollection', 'features': []});
      await tester.pump();
      expect(find.text('Memuat layer...'), findsOneWidget);

      // Complete newest WS request -> wait for compute isolate and verify loading disappears.
      wsCompleter2.complete({'type': 'FeatureCollection', 'features': []});
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      expect(find.text('Memuat layer...'), findsNothing);

      repo.dispose();
    },
  );
}

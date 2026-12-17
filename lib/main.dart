import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'data/api_client.dart';
import 'data/auth_service.dart';
import 'data/gems_api_client.dart';
import 'data/gems_daily_status_service.dart';
import 'data/gems_favorites_store.dart';
import 'data/infrastructure_submit_service.dart';
import 'data/local/app_database.dart';
import 'data/local/asset_local_store.dart';
import 'data/map_theme_api_client.dart';
import 'data/master_data_repository.dart';
import 'data/network/network_status_service.dart';
import 'data/public_asset_api_client.dart';
import 'data/public_map_token_service.dart';
import 'data/region_repository.dart';
import 'data/verification_service.dart';
import 'data/water_asset_repository.dart';
import 'core/theme/app_theme.dart';
import 'features/shell/main_shell.dart';
import 'features/shell/shell_controller.dart';
import 'features/splash/splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Font Inter dibundel di assets/google_fonts agar tidak ada unduhan runtime
  // yang bisa menggagalkan startup saat offline.
  GoogleFonts.config.allowRuntimeFetching = false;

  _configureMemoryLimits();
  _configureErrorHandling();
  _configureMapTileCache();

  runZonedGuarded(() => runApp(const SiatabApp()), (error, stackTrace) {
    debugPrint('Uncaught async error: $error\n$stackTrace');
  });
}

/// Tile OpenStreetMap dikirim dengan header cache yang sudah kedaluwarsa saat
/// diterima, sehingga tanpa pengaturan ini setiap tile di cache selalu dicek
/// ulang ke server sebelum tampil (peta lambat muncul tiap aplikasi dibuka).
/// Anggap tile tersimpan tetap segar 14 hari agar langsung tampil dari cache.
/// Harus dipanggil sebelum peta pertama dibuat (instance bersifat singleton).
void _configureMapTileCache() {
  BuiltInMapCachingProvider.getOrCreateInstance(
    overrideFreshAge: const Duration(days: 14),
  );
}

/// Batasi cache gambar agar peta/tile tidak menghabiskan memori perangkat,
/// dan bersihkan cache saat sistem memberi sinyal memori rendah.
void _configureMemoryLimits() {
  final imageCache = PaintingBinding.instance.imageCache;
  imageCache.maximumSize = 200;
  imageCache.maximumSizeBytes = 64 << 20; // 64 MB
  WidgetsBinding.instance.addObserver(_MemoryPressureObserver());
}

/// Jangan biarkan exception build menampilkan layar merah penuh. Tampilkan
/// kartu ramah dan catat detail teknis ke log untuk diagnosis.
void _configureErrorHandling() {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint(
      'Flutter error: ${details.exceptionAsString()}\n${details.stack}',
    );
  };

  PlatformDispatcher.instance.onError = (error, stackTrace) {
    debugPrint('Uncaught platform error: $error\n$stackTrace');
    return true;
  };

  ErrorWidget.builder = (details) => _FriendlyErrorWidget(details: details);
}

class _MemoryPressureObserver extends WidgetsBindingObserver {
  @override
  void didHaveMemoryPressure() {
    final imageCache = PaintingBinding.instance.imageCache;
    imageCache.clear();
    imageCache.clearLiveImages();
    super.didHaveMemoryPressure();
  }
}

class _FriendlyErrorWidget extends StatelessWidget {
  const _FriendlyErrorWidget({required this.details});

  final FlutterErrorDetails details;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        color: const Color(0xFFFEF2F2),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: Color(0xFFEF4444),
              size: 34,
            ),
            const SizedBox(height: 10),
            const Text(
              'Tampilan gagal dimuat.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Color(0xFF991B1B),
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Coba buka ulang halaman ini. Jika masalah berlanjut, '
              'memori perangkat mungkin penuh.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Color(0xFFB91C1C)),
            ),
            if (kDebugMode) ...[
              const SizedBox(height: 10),
              Text(
                details.exceptionAsString(),
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: Color(0xFF7F1D1D),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class SiatabApp extends StatefulWidget {
  const SiatabApp({super.key});

  @override
  State<SiatabApp> createState() => _SiatabAppState();
}

class _SiatabAppState extends State<SiatabApp> {
  late final AuthService _authService;
  late final ApiClient _apiClient;
  late final WaterAssetRepository _repository;
  late final PublicMapTokenService _publicMapTokenService;
  late final MapThemeApiClient _mapThemeApiClient;
  late final PublicAssetApiClient _publicAssetApiClient;
  late final GemsApiClient _gemsApiClient;
  late final RegionRepository _regionRepository;
  late final MasterDataRepository _masterDataRepository;
  late final InfrastructureSubmitService _submitService;
  late final VerificationService _verificationService;
  late final GemsDailyStatusService _gemsDailyStatusService;
  late final GemsFavoritesStore _gemsFavoritesStore;
  late final NetworkStatusService _networkStatusService;
  late final AssetLocalStore _assetLocalStore;
  late final ShellController _shellController;

  static const _minimumSplashDuration = Duration(seconds: 2);

  bool _minimumSplashElapsed = false;
  Timer? _splashTimer;

  @override
  void initState() {
    super.initState();
    _splashTimer = Timer(_minimumSplashDuration, () {
      if (mounted) setState(() => _minimumSplashElapsed = true);
    });
    _authService = AuthService();
    _apiClient = ApiClient(_authService);
    _publicMapTokenService = PublicMapTokenService();
    _mapThemeApiClient = MapThemeApiClient(_publicMapTokenService);
    _publicAssetApiClient = PublicAssetApiClient(_publicMapTokenService);
    _gemsApiClient = GemsApiClient(_publicMapTokenService);
    _regionRepository = RegionRepository(_publicMapTokenService);
    _masterDataRepository = MasterDataRepository(_publicMapTokenService);
    _submitService = InfrastructureSubmitService(_authService);
    _verificationService = VerificationService(
      _authService,
      _publicMapTokenService,
    );
    _gemsDailyStatusService = GemsDailyStatusService(_gemsApiClient);
    _gemsFavoritesStore = GemsFavoritesStore()..load();
    _networkStatusService = NetworkStatusService();
    _assetLocalStore = AssetLocalStore(AppDatabase.instance);
    _shellController = ShellController();
    _repository = WaterAssetRepository(
      _apiClient,
      _publicAssetApiClient,
      _authService,
      _assetLocalStore,
      _networkStatusService,
    )..verifyStatusFetcher = _verificationService.fetchVerifyStatuses;
    _authService.restoreSession();
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    _repository.dispose();
    _networkStatusService.dispose();
    _shellController.dispose();
    _gemsDailyStatusService.dispose();
    _gemsFavoritesStore.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _authService),
        Provider.value(value: _apiClient),
        ChangeNotifierProvider.value(value: _repository),
        ChangeNotifierProvider.value(value: _networkStatusService),
        ChangeNotifierProvider.value(value: _shellController),
        Provider.value(value: _assetLocalStore),
        Provider.value(value: _publicMapTokenService),
        Provider.value(value: _mapThemeApiClient),
        Provider.value(value: _publicAssetApiClient),
        Provider.value(value: _gemsApiClient),
        Provider.value(value: _regionRepository),
        Provider.value(value: _masterDataRepository),
        Provider.value(value: _submitService),
        Provider.value(value: _verificationService),
        ChangeNotifierProvider.value(value: _gemsDailyStatusService),
        ChangeNotifierProvider.value(value: _gemsFavoritesStore),
      ],
      child: MaterialApp(
        title: 'SIATAB',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: _RootGate(minimumSplashElapsed: _minimumSplashElapsed),
      ),
    );
  }
}

class _RootGate extends StatelessWidget {
  const _RootGate({required this.minimumSplashElapsed});

  final bool minimumSplashElapsed;

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthService>(
      builder: (context, auth, _) {
        final ready = minimumSplashElapsed && auth.isInitialized;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 450),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          child: ready
              ? const _AppShell(key: ValueKey('app_shell'))
              : const SplashScreen(key: ValueKey('splash_screen')),
        );
      },
    );
  }
}

class _AppShell extends StatefulWidget {
  const _AppShell({super.key});

  @override
  State<_AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<_AppShell> {
  @override
  void initState() {
    super.initState();
    // Ditunda sampai frame pertama selesai: loadInitial() memanggil
    // notifyListeners() secara sinkron, yang crash bila terjadi saat build.
    // Guest memakai endpoint publik; pengguna login memakai endpoint privat.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final repository = context.read<WaterAssetRepository>();
      if (repository.allAssets.isEmpty) {
        repository.loadInitial();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return const MainShell();
  }
}

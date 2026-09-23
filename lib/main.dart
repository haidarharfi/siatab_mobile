import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/api_client.dart';
import 'data/auth_service.dart';
import 'data/map_theme_api_client.dart';
import 'data/public_map_token_service.dart';
import 'data/water_asset_repository.dart';
import 'screens/auth/login_screen.dart';
import 'screens/main_shell.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const SiatabApp());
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

  @override
  void initState() {
    super.initState();
    _authService = AuthService();
    _apiClient = ApiClient(_authService);
    _repository = WaterAssetRepository(_apiClient);
    _publicMapTokenService = PublicMapTokenService();
    _mapThemeApiClient = MapThemeApiClient(_publicMapTokenService);
    _authService.restoreSession();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _authService),
        Provider.value(value: _apiClient),
        ChangeNotifierProvider.value(value: _repository),
        Provider.value(value: _mapThemeApiClient),
      ],
      child: MaterialApp(
        title: 'SIATAB',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const _RootGate(),
      ),
    );
  }
}

class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthService>(
      builder: (context, auth, _) {
        if (!auth.isInitialized) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (!auth.isLoggedIn) {
          return const LoginScreen();
        }
        return const _AuthenticatedShell();
      },
    );
  }
}

class _AuthenticatedShell extends StatefulWidget {
  const _AuthenticatedShell();

  @override
  State<_AuthenticatedShell> createState() => _AuthenticatedShellState();
}

class _AuthenticatedShellState extends State<_AuthenticatedShell> {
  @override
  void initState() {
    super.initState();
    final repository = context.read<WaterAssetRepository>();
    if (repository.allAssets.isEmpty) {
      repository.loadInitial();
    }
  }

  @override
  Widget build(BuildContext context) {
    return const MainShell();
  }
}

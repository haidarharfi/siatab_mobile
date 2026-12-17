import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/balai_summary.dart';
import '../models/water_asset.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'local/asset_local_store.dart';
import 'network/network_status_service.dart';
import 'public_asset_api_client.dart';

class _ParseRowsArgs {
  const _ParseRowsArgs(this.category, this.rows);

  final AssetCategory category;
  final List<Map<String, dynamic>> rows;
}

List<WaterAsset> _parseRowsSync(
  AssetCategory category,
  List<Map<String, dynamic>> rows,
) {
  final assets = <WaterAsset>[];
  for (final json in rows) {
    try {
      assets.add(WaterAsset.fromJson(category, json));
    } catch (_) {
      // Satu baris rusak tidak boleh menggagalkan seluruh kategori.
    }
  }
  return assets;
}

List<WaterAsset> _parseRowsIsolate(_ParseRowsArgs args) =>
    _parseRowsSync(args.category, args.rows);

/// Sumber data aset dengan strategi download-once & local-first cache:
/// 1. Tampilkan & pertahankan cache SQLite untuk scope sesi saat ini.
/// 2. Unduh dari API hanya sekali saat cache lokal kosong atau saat pengguna
///    melakukan sinkronisasi manual (`refresh()` / `forceRefresh: true`).
/// 3. Parsing payload besar dijalankan di background isolate (`compute`).
class WaterAssetRepository extends ChangeNotifier {
  WaterAssetRepository(
    this._apiClient,
    this._publicApiClient,
    this._authService,
    this._localStore,
    this._network,
  ) {
    _network.addListener(_onNetworkChanged);
  }

  final ApiClient _apiClient;
  final PublicAssetApiClient _publicApiClient;
  final AuthService _authService;
  final AssetLocalStore _localStore;
  final NetworkStatusService _network;

  static const _pageSize = 500;
  static const _isolateRowThreshold = 150;

  final Map<AssetCategory, List<WaterAsset>> _assets = {
    for (final category in AssetCategory.values) category: [],
  };
  final Map<AssetCategory, bool> _categoryLoading = {
    for (final category in AssetCategory.values) category: false,
  };

  bool _isInitialLoading = false;
  bool _isOffline = false;
  bool _usingCache = false;
  bool _hasLoadedOnce = false;
  bool _wasOnline = true;
  String? _errorMessage;
  DateTime? _lastCacheUpdate;
  int _generation = 0;

  // Derived in-memory caches invalidated whenever assets or visibility scope change.
  String? _derivedCacheKey;
  List<WaterAsset>? _cachedAllAssets;
  List<BalaiSummary>? _cachedBalaiSummaries;
  final Map<AssetCategory, List<WaterAsset>> _cachedCategoryAssets = {};

  bool get isInitialLoading => _isInitialLoading;
  bool get isSyncing =>
      _isInitialLoading || _categoryLoading.values.any((loading) => loading);
  bool get hasLocalCache => _hasAnyData;

  /// True bila pemuatan terakhir gagal dan data yang tampil berasal dari cache.
  bool get isOffline => _isOffline;
  bool get usingCache => _usingCache;
  DateTime? get lastCacheUpdate => _lastCacheUpdate;
  String? get errorMessage => _errorMessage;

  bool get _isPublicMode => _authService.token == null;

  String get _visibilityKey =>
      '${_authService.isOperator}:${_authService.balaiNama ?? ''}';

  void _ensureDerivedCacheFresh() {
    final key = _visibilityKey;
    if (_derivedCacheKey == key) return;
    _invalidateDerivedCache();
    _derivedCacheKey = key;
  }

  void _invalidateDerivedCache() {
    _cachedAllAssets = null;
    _cachedBalaiSummaries = null;
    _cachedCategoryAssets.clear();
  }

  List<WaterAsset> assetsOf(AssetCategory category) {
    _ensureDerivedCacheFresh();
    return _cachedCategoryAssets.putIfAbsent(
      category,
      () => List.unmodifiable(_visible(_assets[category]!)),
    );
  }

  List<WaterAsset> get allAssets {
    _ensureDerivedCacheFresh();
    return _cachedAllAssets ??= List.unmodifiable(
      _visible(AssetCategory.values.expand((c) => _assets[c]!)),
    );
  }

  List<BalaiSummary> get balaiSummaries {
    _ensureDerivedCacheFresh();
    return _cachedBalaiSummaries ??= List.unmodifiable(
      BalaiSummary.fromAssets(allAssets),
    );
  }

  int loadedCountOf(AssetCategory category) => assetsOf(category).length;

  /// Operator hanya melihat infrastruktur milik balai akunnya.
  /// Admin, Pengawas, dan pengunjung publik melihat seluruh balai.
  Iterable<WaterAsset> _visible(Iterable<WaterAsset> assets) {
    if (!_authService.isOperator) return assets;
    final balai = _authService.balaiNama;
    if (balai == null || balai.isEmpty) return assets;
    final target = balai.toLowerCase();
    return assets.where((a) => (a.balai ?? '').toLowerCase() == target);
  }

  bool isCategoryLoading(AssetCategory category) =>
      _categoryLoading[category] ?? false;

  Future<void> loadInitial({bool forceRefresh = false}) async {
    if (!forceRefresh && _hasLoadedOnce && _hasAnyData) {
      return;
    }

    final generation = ++_generation;
    _isInitialLoading = true;
    _errorMessage = null;
    if (forceRefresh || !_hasAnyData) {
      for (final category in AssetCategory.values) {
        if (!_hasAnyData) _assets[category] = [];
        _categoryLoading[category] = true;
      }
      _invalidateDerivedCache();
    }
    notifyListeners();

    final scope = _authService.cacheScope;
    if (!forceRefresh && !_hasAnyData) {
      await _loadCache(scope, generation);
      if (generation != _generation) return;
    }

    // Download-once strategy: if local cache already holds data and this is not
    // an explicit manual sync, serve directly from local cache without network calls.
    if (!forceRefresh && _hasAnyData) {
      _hasLoadedOnce = true;
      _isInitialLoading = false;
      _usingCache = true;
      _isOffline = !_network.isOnline;
      for (final category in AssetCategory.values) {
        _categoryLoading[category] = false;
      }
      notifyListeners();
      return;
    }

    final online = await _network.checkNow();
    if (generation != _generation) return;

    if (!online) {
      _isOffline = true;
      _isInitialLoading = false;
      for (final category in AssetCategory.values) {
        _categoryLoading[category] = false;
      }
      if (_hasAnyData) {
        _usingCache = true;
        _hasLoadedOnce = true;
      } else {
        _errorMessage =
            'Anda sedang offline dan data belum pernah diunduh di perangkat ini.';
      }
      notifyListeners();
      return;
    }

    _isOffline = false;
    await Future.wait(
      AssetCategory.values.map(
        (category) => _loadCategory(category, generation, scope),
      ),
    );
    if (generation != _generation) return;
    _isInitialLoading = false;
    if (_hasAnyData) {
      _hasLoadedOnce = true;
      _lastCacheUpdate ??= DateTime.now();
    }
    if (!_isOffline) _usingCache = false;
    notifyListeners();
  }

  /// Mengosongkan data saat mode akun berubah (guest <-> login) agar data
  /// pengguna sebelumnya tidak sempat tampil di sesi baru.
  void clear() {
    _generation++;
    _isInitialLoading = false;
    _isOffline = false;
    _usingCache = false;
    _hasLoadedOnce = false;
    _lastCacheUpdate = null;
    _errorMessage = null;
    for (final category in AssetCategory.values) {
      _assets[category] = [];
      _categoryLoading[category] = false;
    }
    _invalidateDerivedCache();
    notifyListeners();
  }

  Future<void> refresh() => loadInitial(forceRefresh: true);

  bool get _hasAnyData => _assets.values.any((assets) => assets.isNotEmpty);

  Future<void> _loadCache(String scope, int generation) async {
    try {
      final cached = await _localStore.readAll(scope);
      if (generation != _generation ||
          cached.isEmpty ||
          _authService.cacheScope != scope) {
        return;
      }

      for (final entry in cached.entries) {
        _assets[entry.key] = await _parseRows(entry.key, entry.value);
        if (generation != _generation) return;
      }
      _invalidateDerivedCache();
      _lastCacheUpdate = await _localStore.lastUpdated(scope);
      if (generation != _generation || _authService.cacheScope != scope) {
        return;
      }
      _usingCache = _hasAnyData;
      _isInitialLoading = false;
      notifyListeners();
    } catch (_) {
      // Cache rusak/tidak tersedia: lanjut ke pengambilan jaringan.
    }
  }

  Future<void> _loadCategory(
    AssetCategory category,
    int generation,
    String scope,
  ) async {
    if (!category.supportsRemote || (_isPublicMode && !category.supportsPublic)) {
      if (generation == _generation) {
        _assets[category] = [];
        _categoryLoading[category] = false;
        _invalidateDerivedCache();
        notifyListeners();
      }
      return;
    }

    try {
      // Embung belum punya endpoint privat yang terdokumentasi; pakai endpoint
      // publik `/api/public/embung` untuk semua peran. Operator tetap tersaring
      // per balai lewat `_visible()`.
      final usePublic =
          _isPublicMode || category == AssetCategory.embung;
      final rows = usePublic
          ? await _loadPublicRows(category, generation)
          : await _loadPrivateRows(category, generation);
      if (generation != _generation ||
          rows == null ||
          _authService.cacheScope != scope) {
        return;
      }

      final assets = await _parseRows(category, rows);
      if (generation != _generation) return;
      _assets[category] = assets;
      _invalidateDerivedCache();
      await _localStore.saveCategory(scope, category, rows);
      if (generation == _generation) {
        _lastCacheUpdate = DateTime.now();
        notifyListeners();
      }
    } on ApiException catch (e) {
      _handleCategoryError(category, generation, e.message);
    } on PublicAssetException catch (e) {
      _handleCategoryError(category, generation, e.message);
    } catch (_) {
      _handleCategoryError(
        category,
        generation,
        'Gagal memuat data ${category.label}.',
      );
    } finally {
      if (generation == _generation) {
        _categoryLoading[category] = false;
        notifyListeners();
      }
    }
  }

  void _handleCategoryError(
    AssetCategory category,
    int generation,
    String message,
  ) {
    if (generation != _generation) return;
    _isOffline = true;
    if (_assets[category]!.isEmpty) {
      _errorMessage = message;
    } else {
      _usingCache = true;
    }
  }

  Future<List<Map<String, dynamic>>?> _loadPublicRows(
    AssetCategory category,
    int generation,
  ) async {
    final firstPage = await _publicApiClient.fetchPage(
      category,
      skip: 0,
      includeTotalCount: true,
    );
    if (generation != _generation) return null;

    var combined = [...firstPage.data];
    _assets[category] = await _parseRows(category, combined);
    _invalidateDerivedCache();
    notifyListeners();

    final total = firstPage.totalCount;
    if (total != null && total > combined.length) {
      final offsets = <int>[];
      for (
        var skip = PublicAssetApiClient.pageSize;
        skip < total;
        skip += PublicAssetApiClient.pageSize
      ) {
        offsets.add(skip);
      }

      final results = await Future.wait(
        offsets.map((skip) => _publicApiClient.fetchPage(category, skip: skip)),
      );

      for (final page in results) {
        if (generation != _generation) return null;
        combined = [...combined, ...page.data];
      }

      _assets[category] = await _parseRows(category, combined);
      _invalidateDerivedCache();
      notifyListeners();
    }

    return combined;
  }

  Future<List<Map<String, dynamic>>?> _loadPrivateRows(
    AssetCategory category,
    int generation,
  ) async {
    final firstPage = await _fetchPage(category, page: 1, limit: _pageSize);
    if (generation != _generation) return null;

    var combined = [...firstPage.data];
    _assets[category] = await _parseRows(category, combined);
    _invalidateDerivedCache();
    notifyListeners();

    final totalPages = firstPage.totalPages;
    if (category.supportsPagination && totalPages != null && totalPages > 1) {
      final remainingPages = List.generate(totalPages - 1, (i) => i + 2);
      final results = await Future.wait(
        remainingPages.map(
          (p) => _fetchPage(category, page: p, limit: _pageSize),
        ),
      );

      for (final page in results) {
        if (generation != _generation) return null;
        combined = [...combined, ...page.data];
      }

      _assets[category] = await _parseRows(category, combined);
      _invalidateDerivedCache();
      notifyListeners();
    }

    return combined;
  }

  Future<ApiPage> _fetchPage(
    AssetCategory category, {
    required int page,
    required int limit,
  }) {
    return _apiClient.getPaginated(category.apiPath, limit: limit, page: page);
  }

  Future<List<WaterAsset>> _parseRows(
    AssetCategory category,
    List<Map<String, dynamic>> rows,
  ) {
    if (rows.length >= _isolateRowThreshold) {
      return compute(_parseRowsIsolate, _ParseRowsArgs(category, rows));
    }
    return Future.value(_parseRowsSync(category, rows));
  }

  void _onNetworkChanged() {
    final online = _network.isOnline;
    if (online && !_wasOnline && !_isInitialLoading && !_hasAnyData) {
      _wasOnline = online;
      unawaited(loadInitial());
    } else {
      _wasOnline = online;
    }
  }

  @override
  void dispose() {
    _network.removeListener(_onNetworkChanged);
    super.dispose();
  }
}

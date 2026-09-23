import 'package:flutter/foundation.dart';

import '../models/water_asset.dart';
import 'api_client.dart';

class WaterAssetRepository extends ChangeNotifier {
  WaterAssetRepository(this._apiClient);

  final ApiClient _apiClient;

  static const _pageSize = 500;

  final Map<AssetCategory, List<WaterAsset>> _assets = {
    for (final category in AssetCategory.values) category: [],
  };
  final Map<AssetCategory, bool> _categoryLoading = {
    for (final category in AssetCategory.values) category: false,
  };

  bool _isInitialLoading = false;
  String? _errorMessage;

  bool get isInitialLoading => _isInitialLoading;
  String? get errorMessage => _errorMessage;

  List<WaterAsset> assetsOf(AssetCategory category) => List.unmodifiable(_assets[category]!);

  List<WaterAsset> get allAssets => AssetCategory.values.expand((c) => _assets[c]!).toList();

  int loadedCountOf(AssetCategory category) => _assets[category]!.length;

  bool isCategoryLoading(AssetCategory category) => _categoryLoading[category] ?? false;

  Future<void> loadInitial() async {
    _isInitialLoading = true;
    _errorMessage = null;
    notifyListeners();

    await Future.wait(AssetCategory.values.map(_loadCategoryFully));

    _isInitialLoading = false;
    notifyListeners();
  }

  Future<void> _loadCategoryFully(AssetCategory category) async {
    _categoryLoading[category] = true;

    final firstPage = await _fetchPage(category, page: 1, limit: _pageSize);
    if (firstPage == null) {
      _categoryLoading[category] = false;
      return;
    }

    var combined = firstPage.data.map((json) => WaterAsset.fromJson(category, json)).toList();
    _assets[category] = combined;
    notifyListeners();

    final totalPages = firstPage.totalPages;
    if (category.supportsPagination && totalPages != null && totalPages > 1) {
      final remainingPages = List.generate(totalPages - 1, (i) => i + 2);
      final results = await Future.wait(
        remainingPages.map((p) => _fetchPage(category, page: p, limit: _pageSize)),
      );

      for (final page in results) {
        if (page == null) continue;
        combined = [...combined, ...page.data.map((json) => WaterAsset.fromJson(category, json))];
      }
      _assets[category] = combined;
    }

    _categoryLoading[category] = false;
    notifyListeners();
  }

  Future<ApiPage?> _fetchPage(AssetCategory category, {required int page, required int limit}) async {
    try {
      return await _apiClient.getPaginated(category.apiPath, limit: limit, page: page);
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (_) {
      _errorMessage = 'Gagal memuat data ${category.label}.';
      return null;
    }
  }
}

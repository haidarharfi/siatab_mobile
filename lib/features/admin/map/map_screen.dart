import 'dart:async';

import 'package:flutter/foundation.dart' show compute, debugPrint;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:provider/provider.dart';

import '../../../data/auth_service.dart';
import '../../../data/gems_api_client.dart';
import '../../../data/gems_favorites_store.dart';
import '../../../data/map_theme_api_client.dart';
import '../../../data/water_asset_repository.dart';
import '../../../models/gems.dart';
import '../../../models/map_boundary.dart';
import '../../../models/water_asset.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/shared/asset_detail_sheet.dart';
import '../../shell/shell_controller.dart';
import 'gems_device_sheet.dart';
import 'map_geo_service.dart';
import 'map_overlays.dart';
import '../shared/boundary_detail_sheet.dart';
import '../shared/coordinate_detail_sheet.dart';
import 'asset_search_sheet.dart';
import 'gems_status_summary_screen.dart';

enum _MapMode { assets, gems }

enum BaseMapStyle {
  street(
    label: 'Standar',
    subtitle: 'Peta jalan & wilayah OpenStreetMap',
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    icon: Icons.map_outlined,
  ),
  satellite(
    label: 'Satelit',
    subtitle: 'Citra satelit resolusi tinggi (Esri Imagery)',
    urlTemplate:
        'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
    icon: Icons.satellite_alt_rounded,
  ),
  topo(
    label: 'Topografi',
    subtitle: 'Kontur medan & hidrologi (Esri World Topo)',
    urlTemplate:
        'https://server.arcgisonline.com/ArcGIS/rest/services/World_Topo_Map/MapServer/tile/{z}/{y}/{x}',
    icon: Icons.terrain_rounded,
  );

  const BaseMapStyle({
    required this.label,
    required this.subtitle,
    required this.urlTemplate,
    required this.icon,
  });

  final String label;
  final String subtitle;
  final String urlTemplate;
  final IconData icon;
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with TickerProviderStateMixin {
  static const _indonesiaCenter = LatLng(-2.5, 118.0);
  static const _indonesiaZoom = 5.0;
  static const _minZoom = 3.0;
  static const _maxZoom = 18.0;

  final MapController _mapController = MapController();
  late final AnimationController _zoomAnimController;
  Animation<double>? _zoomAnimation;
  AnimationController? _moveAnimController;

  final Set<AssetCategory> _selectedCategories = <AssetCategory>{};
  late final ShellController _shellController;
  String? _balaiFilter;
  String? _pendingBalaiFit;
  int _lastMapRequestId = 0;
  int _lastManualMapRequestId = 0;
  LatLng? _myLocation;
  bool _locating = false;
  LatLng? _pickedPoint;
  bool _resolvingInitialView = true;
  LatLng _initialCenter = _indonesiaCenter;
  double _initialZoom = _indonesiaZoom;
  double _currentZoom = _indonesiaZoom;
  bool _showFilterBar = true;
  bool _showMapTools = false;
  bool _showCategoryHint = true;
  Timer? _categoryHintTimer;
  bool _measuring = false;
  LatLng? _measureStart;
  final List<(LatLng, LatLng)> _measureLines = [];
  BaseMapStyle _baseMapStyle = BaseMapStyle.satellite;
  bool _satelliteLabels = true;
  LatLngBounds? _viewportPaddedBounds;
  double _lastViewportZoom = _indonesiaZoom;

  // User-centered nearby radius geofence state
  LatLng? _nearbyCenterPoint;
  double _nearbyRadiusKm = 3.0;
  List<NearbyAssetMatch> _nearbyMatches = const [];
  bool _nearbyLoading = false;
  WaterAsset? _focusedNearbyAsset;

  /// Aset hasil pencarian: selalu ditampilkan walau filter kategori/balai
  /// sedang tidak menampilkannya.
  WaterAsset? _searchedAsset;

  // In-app & external routing state
  WaterAsset? _routeDestination;
  LatLng? _routeOrigin;
  RouteResult? _routeResult;
  bool _routeLoading = false;
  bool _navigating = false;
  int _navStepIndex = 0;
  bool _navAutoPlaying = false;
  Timer? _navSimTimer;

  double _lineDistanceMeters((LatLng, LatLng) line) {
    return const Distance().as(LengthUnit.Meter, line.$1, line.$2);
  }

  void _addMeasurePoint(LatLng point) {
    setState(() {
      final start = _measureStart;
      if (start == null) {
        _measureStart = point;
      } else {
        _measureLines.add((start, point));
        _measureStart = null;
      }
    });
  }

  late final MapThemeApiClient _mapThemeApiClient;
  final Map<ThematicLayer, bool> _activeLayers = {
    for (final layer in ThematicLayer.values) layer: false,
  };
  final Map<ThematicLayer, List<MapBoundaryFeature>> _boundaryFeatures = {};
  final Map<ThematicLayer, bool> _boundaryLoading = {};
  final Map<ThematicLayer, int> _layerRequestTokens = {};
  final Map<String, List<MapBoundaryFeature>> _boundaryCache = {};
  String? _boundaryError;
  Timer? _boundaryDebounce;
  int _layerRevision = 0;

  late final GemsApiClient _gemsApiClient;
  _MapMode _mode = _MapMode.assets;
  GemsSnapshot? _gemsSnapshot;
  bool _gemsLoading = false;
  bool _gemsInFlight = false;
  String? _gemsError;
  GemsSensorType? _gemsSensorFilter;
  int _mapReloadToken = 0;

  /// Layers whose polygons get a distinct color per zone name instead of one
  /// flat color per layer - these tend to have several visually adjacent
  /// zones (CAT basins, river regions, aquifer systems, rock formations)
  /// that are hard to tell apart when painted identically.
  static const _perPolygonColorLayers = {
    ThematicLayer.cat,
    ThematicLayer.ws,
    ThematicLayer.hidro,
    ThematicLayer.geologi,
  };

  final Map<ThematicLayer, double> _polygonOpacity = {
    for (final layer in ThematicLayer.values) layer: 0.5,
  };

  Color _fillColorFor(MapBoundaryFeature feature) {
    final layer = feature.layer;
    final opacity = _polygonOpacity[layer] ?? 0.5;
    final baseColor = _perPolygonColorLayers.contains(layer)
        ? _colorForName(feature.name)
        : layer.borderColor;
    return baseColor.withValues(alpha: opacity);
  }

  Color _borderColorFor(MapBoundaryFeature feature) {
    final layer = feature.layer;
    if (!_perPolygonColorLayers.contains(layer)) return layer.borderColor;
    return _colorForName(feature.name);
  }

  /// Deterministic, well-spread color per zone name - same name always maps
  /// to the same hue so it stays consistent as the user pans/zooms.
  Color _colorForName(String name) {
    final hash = name.codeUnits.fold<int>(0, (acc, c) => acc * 31 + c);
    final hue = (hash % 360).toDouble();
    return HSLColor.fromAHSL(1, hue, 0.65, 0.5).toColor();
  }

  bool _featureContains(MapBoundaryFeature feature, LatLng point) {
    for (final ring in feature.rings) {
      if (_ringContains(ring, point)) return true;
    }
    return false;
  }

  /// Even-odd ray casting - good enough for a tap-lookup, not for precise
  /// area math (that's what [MapBoundaryFeature.boundingBoxArea] is for).
  bool _ringContains(List<LatLng> ring, LatLng point) {
    var inside = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final vi = ring[i];
      final vj = ring[j];
      final intersects =
          (vi.latitude > point.latitude) != (vj.latitude > point.latitude) &&
          point.longitude <
              (vj.longitude - vi.longitude) *
                      (point.latitude - vi.latitude) /
                      (vj.latitude - vi.latitude) +
                  vi.longitude;
      if (intersects) inside = !inside;
    }
    return inside;
  }

  bool get _anyLayerActive => _activeLayers.values.any((v) => v);

  bool get _anyBoundaryLoading => _boundaryLoading.values.any((v) => v);

  ThematicLayer? get _pendingZoomLayer {
    ThematicLayer? pending;
    for (final layer in ThematicLayer.values) {
      if (_activeLayers[layer] == true && _currentZoom < layer.minZoom) {
        if (pending == null || layer.minZoom < pending.minZoom) {
          pending = layer;
        }
      }
    }
    return pending;
  }

  @override
  void initState() {
    super.initState();
    _mapThemeApiClient = context.read<MapThemeApiClient>();
    _gemsApiClient = context.read<GemsApiClient>();
    _shellController = context.read<ShellController>();
    _shellController.addListener(_onShellChanged);
    _zoomAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    _categoryHintTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _showCategoryHint = false);
    });
    _resolveInitialView();
  }

  void _onShellChanged() {
    if (!mounted) return;
    final requestId = _shellController.mapRequestId;
    final manualRequestId = _shellController.manualMapRequestId;
    final balai = _shellController.balaiFilter;

    if (requestId != _lastMapRequestId) {
      _lastMapRequestId = requestId;
      _lastManualMapRequestId = manualRequestId;
      setState(() {
        _balaiFilter = balai;
        _selectedCategories.clear();
        _mode = _MapMode.assets;
        _showCategoryHint = false;
      });
      _fitToBalai(balai);
      return;
    }

    if (manualRequestId != _lastManualMapRequestId) {
      _lastManualMapRequestId = manualRequestId;
      final hadBalai = _balaiFilter != null;
      _pendingBalaiFit = null;
      setState(() {
        _balaiFilter = null;
        if (hadBalai) _selectedCategories.clear();
        if (_selectedCategories.isEmpty) _showCategoryHint = true;
      });
      if (hadBalai && !_resolvingInitialView) {
        _animatedMoveTo(_indonesiaCenter, _indonesiaZoom);
      }
      return;
    }

    if (balai != _balaiFilter) {
      setState(() {
        _balaiFilter = balai;
        if (balai == null && _selectedCategories.isEmpty) {
          _showCategoryHint = true;
        }
      });
    }
  }

  void _toggleCategory(AssetCategory category) {
    setState(() {
      if (!_selectedCategories.remove(category)) {
        _selectedCategories.add(category);
      }
    });
  }

  void _clearCategoryFilter() {
    if (_selectedCategories.isEmpty) return;
    setState(() {
      _selectedCategories.clear();
      _showCategoryHint = true;
    });
  }

  void _fitToBalai(String? balai) {
    if (balai == null || balai.isEmpty) return;
    if (_resolvingInitialView) {
      _pendingBalaiFit = balai;
      return;
    }

    final repository = context.read<WaterAssetRepository>();
    final points = repository.allAssets
        .where((a) => a.hasValidCoordinates && _matchesBalai(a, balai))
        .map((a) => LatLng(a.lat, a.lng))
        .toList();
    if (points.isEmpty) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(points),
            padding: const EdgeInsets.all(48),
          ),
        );
      } catch (_) {
        // Peta belum siap; posisi awal tetap aman.
      }
    });
  }

  bool _matchesBalai(WaterAsset asset, String balai) {
    return (asset.balai ?? '').trim().toLowerCase() ==
        balai.trim().toLowerCase();
  }

  Future<void> _resolveInitialView() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      final permission = await Geolocator.checkPermission();
      final alreadyGranted =
          permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;

      if (serviceEnabled && alreadyGranted) {
        final lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown != null) {
          final point = LatLng(lastKnown.latitude, lastKnown.longitude);
          _initialCenter = point;
          _initialZoom = 14;
          _myLocation = point;
        }
      }
    } catch (_) {
      // fall back to default Indonesia-wide view
    }

    if (mounted) {
      setState(() {
        _resolvingInitialView = false;
        _currentZoom = _initialZoom;
      });
      final pending = _pendingBalaiFit;
      if (pending != null) {
        _pendingBalaiFit = null;
        _fitToBalai(pending);
      }
    }
    _detectLocation();
  }

  @override
  void dispose() {
    _shellController.removeListener(_onShellChanged);
    _boundaryDebounce?.cancel();
    _categoryHintTimer?.cancel();
    _navSimTimer?.cancel();
    _moveAnimController?.dispose();
    _zoomAnimController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  static const _maxActiveLayers = 2;

  int get _activeLayerCount => _activeLayers.values.where((v) => v).length;

  int _nextLayerToken(ThematicLayer layer) {
    final next = (_layerRequestTokens[layer] ?? 0) + 1;
    _layerRequestTokens[layer] = next;
    return next;
  }

  bool _isStaleLayerRequest(ThematicLayer layer, int token) {
    return !mounted ||
        _mode != _MapMode.assets ||
        _activeLayers[layer] != true ||
        _layerRequestTokens[layer] != token;
  }

  bool _toggleLayer(ThematicLayer layer) {
    final turningOn = !(_activeLayers[layer] ?? false);
    if (turningOn && _activeLayerCount >= _maxActiveLayers) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Maksimal $_maxActiveLayers layer tematik aktif sekaligus. Matikan salah satu dulu.',
          ),
        ),
      );
      return false;
    }
    setState(() {
      _activeLayers[layer] = turningOn;
      _layerRevision++;
      if (!turningOn) {
        _nextLayerToken(layer);
        _boundaryLoading[layer] = false;
        _boundaryFeatures[layer] = const [];
        if (!_anyLayerActive) _boundaryError = null;
      }
    });
    if (turningOn) {
      _scheduleBoundaryRefresh(immediate: true);
    }
    return true;
  }

  LatLngBounds _expandBounds(LatLngBounds b, double factor) {
    final dLat = (b.north - b.south).abs() * factor;
    final dLng = (b.east - b.west).abs() * factor;
    return LatLngBounds(
      LatLng((b.south - dLat).clamp(-89.9, 89.9), (b.west - dLng).clamp(-180.0, 180.0)),
      LatLng((b.north + dLat).clamp(-89.9, 89.9), (b.east + dLng).clamp(-180.0, 180.0)),
    );
  }

  bool _boundsContains(LatLngBounds outer, LatLngBounds inner) {
    return outer.south <= inner.south &&
        outer.north >= inner.north &&
        outer.west <= inner.west &&
        outer.east >= inner.east;
  }

  void _updateViewportBoundsIfNeeded({bool force = false}) {
    if (!mounted) return;
    try {
      final visible = _mapController.camera.visibleBounds;
      final zoom = _mapController.camera.zoom;
      final needsUpdate =
          force ||
          _viewportPaddedBounds == null ||
          !_boundsContains(_viewportPaddedBounds!, visible) ||
          (_lastViewportZoom - zoom).abs() >= 0.75;
      if (needsUpdate) {
        setState(() {
          _viewportPaddedBounds = _expandBounds(visible, 0.25);
          _lastViewportZoom = zoom;
        });
      }
    } catch (_) {
      // Camera not laid out yet.
    }
  }

  void _onMapEvent(MapEvent event) {
    final zoom = _mapController.camera.zoom;
    if ((zoom - _currentZoom).abs() > 0.01) {
      setState(() => _currentZoom = zoom);
    }
    _updateViewportBoundsIfNeeded();
    if (!_anyLayerActive) return;

    var invalidatedUnderZoom = false;
    for (final layer in ThematicLayer.values) {
      if (_activeLayers[layer] == true && zoom < layer.minZoom) {
        if ((_boundaryFeatures[layer]?.isNotEmpty ?? false) ||
            (_boundaryLoading[layer] == true)) {
          _nextLayerToken(layer);
          _boundaryFeatures[layer] = const [];
          _boundaryLoading[layer] = false;
          invalidatedUnderZoom = true;
        }
      }
    }
    if (invalidatedUnderZoom && mounted) {
      setState(() {});
    }

    _scheduleBoundaryRefresh();
  }

  void _scheduleBoundaryRefresh({bool immediate = false}) {
    _boundaryDebounce?.cancel();
    if (immediate) {
      _refreshBoundaries();
      return;
    }
    _boundaryDebounce = Timer(
      const Duration(milliseconds: 600),
      _refreshBoundaries,
    );
  }

  Future<void> _refreshBoundaries() async {
    if (!mounted || _mode != _MapMode.assets) return;
    final zoom = _mapController.camera.zoom;
    final bounds = _mapController.camera.visibleBounds;
    final bbox = [bounds.west, bounds.south, bounds.east, bounds.north];

    if (_boundaryError != null) {
      setState(() => _boundaryError = null);
    }

    final futures = <Future<void>>[];
    for (final layer in ThematicLayer.values) {
      if (_activeLayers[layer] != true) continue;

      if (zoom < layer.minZoom) {
        _nextLayerToken(layer);
        if ((_boundaryFeatures[layer]?.isNotEmpty ?? false) ||
            (_boundaryLoading[layer] == true)) {
          setState(() {
            _boundaryFeatures[layer] = const [];
            _boundaryLoading[layer] = false;
          });
        }
        continue;
      }

      final key =
          '${layer.name}:${bbox.map((v) => v.toStringAsFixed(3)).join(',')}';
      final cached = _boundaryCache[key];
      if (cached != null) {
        _nextLayerToken(layer);
        if (mounted) {
          setState(() {
            _boundaryFeatures[layer] = cached;
            _boundaryLoading[layer] = false;
          });
        }
        continue;
      }

      final token = _nextLayerToken(layer);
      futures.add(_fetchLayerBoundary(layer, bbox, key, token));
    }

    if (futures.isNotEmpty) {
      await Future.wait(futures);
    }
  }

  Future<void> _fetchLayerBoundary(
    ThematicLayer layer,
    List<double> bbox,
    String cacheKey,
    int token,
  ) async {
    if (_isStaleLayerRequest(layer, token)) return;
    setState(() => _boundaryLoading[layer] = true);

    try {
      final geojson = await _mapThemeApiClient.fetchGeoJson(
        layer.apiPath,
        bbox: bbox,
      );
      if (_isStaleLayerRequest(layer, token)) return;

      final features = await compute(
        parseBoundaryGeoJson,
        ParseBoundaryArgs(geojson: geojson, layer: layer),
      );
      _boundaryCache[cacheKey] = features;
      if (_isStaleLayerRequest(layer, token)) return;

      setState(() {
        _boundaryFeatures[layer] = features;
        _boundaryLoading[layer] = false;
      });
    } on MapThemeException catch (e) {
      if (_isStaleLayerRequest(layer, token)) return;
      setState(() {
        _boundaryError ??= e.message;
        _boundaryLoading[layer] = false;
      });
    } catch (_) {
      if (_isStaleLayerRequest(layer, token)) return;
      setState(() {
        _boundaryError ??= 'Gagal memuat layer ${layer.label}.';
        _boundaryLoading[layer] = false;
      });
    }
  }

  /// Restores the map screen to its just-opened state: no thematic layers,
  /// default color transparency, no category filter, and camera back at the
  /// initial view (user location if it was available at launch, otherwise
  /// the Indonesia-wide view) - without re-running location resolution.
  void _resetMapView() {
    _boundaryDebounce?.cancel();
    setState(() {
      for (final layer in ThematicLayer.values) {
        _activeLayers[layer] = false;
        _polygonOpacity[layer] = 0.5;
        _nextLayerToken(layer);
      }
      _boundaryFeatures.clear();
      _boundaryLoading.clear();
      _boundaryError = null;
      _selectedCategories.clear();
      _balaiFilter = null;
      _showFilterBar = true;
      _showCategoryHint = true;
      _pickedPoint = null;
      _measuring = false;
      _measureStart = null;
      _measureLines.clear();
      _mode = _MapMode.assets;
      _gemsSensorFilter = null;
      _baseMapStyle = BaseMapStyle.satellite;
      _satelliteLabels = true;
      _nearbyCenterPoint = null;
      _nearbyMatches = const [];
      _nearbyLoading = false;
      _focusedNearbyAsset = null;
      _searchedAsset = null;
      _routeDestination = null;
      _routeOrigin = null;
      _routeResult = null;
      _routeLoading = false;
      _navigating = false;
      _navStepIndex = 0;
      _navAutoPlaying = false;
      _navSimTimer?.cancel();
    });
    _shellController.clearBalaiFilter();
    _animatedMoveTo(_initialCenter, _initialZoom);
  }

  List<GemsWell> get _visibleGemsWells {
    final snapshot = _gemsSnapshot;
    if (snapshot == null) return const [];
    final filter = _gemsSensorFilter;
    return snapshot.wellsWithCoordinates
        .where((well) => filter == null || well.sensors.contains(filter))
        .toList();
  }

  void _setMapMode(_MapMode mode) {
    if (mode == _mode) return;
    setState(() {
      _mode = mode;
      _showCategoryHint = false;
      if (mode == _MapMode.gems) {
        _measuring = false;
        _measureStart = null;
        _measureLines.clear();
        _layerRevision++;
        for (final layer in ThematicLayer.values) {
          _activeLayers[layer] = false;
          _nextLayerToken(layer);
        }
        _boundaryFeatures.clear();
        _boundaryLoading.clear();
        _boundaryError = null;
      }
    });
    if (mode == _MapMode.gems && _gemsSnapshot == null) {
      _loadGems();
    }
  }

  Future<void> _loadGems({bool force = false}) async {
    if (_gemsInFlight) return;
    _gemsInFlight = true;
    if (mounted) {
      setState(() {
        _gemsLoading = true;
        _gemsError = null;
      });
    }

    try {
      final snapshot = await _gemsApiClient.fetchSnapshot(force: force);
      if (!mounted) return;
      setState(() => _gemsSnapshot = snapshot);
    } on GemsApiException catch (error) {
      debugPrint('Gagal memuat GeMS: ${error.message}');
      if (mounted) setState(() => _gemsError = describeGemsError(error));
    } catch (error) {
      debugPrint('Gagal memuat GeMS: $error');
      if (mounted) setState(() => _gemsError = describeGemsError(error));
    } finally {
      _gemsInFlight = false;
      if (mounted) setState(() => _gemsLoading = false);
    }
  }

  void _openGemsStatusSummary() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const GemsStatusSummaryScreen()),
    );
  }

  void _showGemsDetail(GemsWell well) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => GemsDeviceSheet(
        well: well,
        client: _gemsApiClient,
        referenceTime: _gemsSnapshot?.referenceTime ?? DateTime.now(),
      ),
    );
  }

  bool _boundaryDetailOpen = false;

  void _showBoundaryDetail(List<MapBoundaryFeature> features, LatLng point) {
    if (_boundaryDetailOpen) return;
    _boundaryDetailOpen = true;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => BoundaryDetailSheet(features: features, point: point),
    ).whenComplete(() => _boundaryDetailOpen = false);
  }

  void _showCoordinateDetail(LatLng point) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => CoordinateDetailSheet(point: point),
    );
  }

  Future<void> _openLayerPicker() async {
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Layer Peta Tematik',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          tooltip: 'Tutup',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => Navigator.of(sheetContext).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tampilkan batas wilayah di atas peta.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Maksimal $_maxActiveLayers layer aktif bersamaan.',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final layer in ThematicLayer.values) ...[
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _activeLayers[layer] ?? false,
                        activeThumbColor: AppColors.primary,
                        title: Text(layer.label),
                        subtitle: Text(
                          'Aktif mulai level zoom ${layer.minZoom.toInt()}',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        onChanged:
                            (_activeLayers[layer] ?? false) ||
                                _activeLayerCount < _maxActiveLayers
                            ? (_) {
                                _toggleLayer(layer);
                                setSheetState(() {});
                              }
                            : null,
                      ),
                      Row(
                        children: [
                          Text(
                            'Transparansi Warna',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                          const Spacer(),
                          Text(
                            '${((_polygonOpacity[layer] ?? 0.5) * 100).round()}%',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: _polygonOpacity[layer] ?? 0.5,
                        min: 0.1,
                        max: 1,
                        activeColor: AppColors.primary,
                        onChanged: (value) {
                          setState(() => _polygonOpacity[layer] = value);
                          setSheetState(() {});
                        },
                      ),
                      const SizedBox(height: 4),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (!mounted) return;
    // Saat sheet ditutup peta bisa belum sempat repaint dengan layer yang
    // baru diaktifkan. Paksa rebuild + muat ulang boundary agar polygon
    // langsung terlihat tanpa harus berpindah tab.
    setState(() => _layerRevision++);
    if (_anyLayerActive) {
      _scheduleBoundaryRefresh(immediate: true);
    }
  }

  Future<void> _openBaseMapPicker() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Jenis Peta Dasar',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          tooltip: 'Tutup',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => Navigator.of(sheetContext).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pilih tampilan peta jalan, citra satelit, atau topografi.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 14),
                    for (final style in BaseMapStyle.values) ...[
                      _BaseMapOptionCard(
                        style: style,
                        selected: _baseMapStyle == style,
                        onTap: () {
                          setState(() => _baseMapStyle = style);
                          setSheetState(() {});
                        },
                      ),
                      if (style != BaseMapStyle.values.last)
                        const SizedBox(height: 10),
                    ],
                    if (_baseMapStyle == BaseMapStyle.satellite) ...[
                      const SizedBox(height: 12),
                      Container(
                        decoration: AppDecorations.card(
                          color: AppColors.surface,
                          radius: 14,
                          boxShadow: const [],
                        ),
                        child: Material(
                          type: MaterialType.transparency,
                          child: SwitchListTile(
                            value: _satelliteLabels,
                            activeThumbColor: AppColors.primary,
                            title: const Text(
                              'Label Wilayah & Jalan',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            subtitle: const Text(
                              'Tampilkan nama kota/daerah di atas citra satelit',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textMuted,
                              ),
                            ),
                            onChanged: (value) {
                              setState(() => _satelliteLabels = value);
                              setSheetState(() {});
                            },
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _animateZoom(double delta) {
    final currentZoom = _mapController.camera.zoom;
    final targetZoom = (currentZoom + delta).clamp(_minZoom, _maxZoom);
    if (targetZoom == currentZoom) return;

    final center = _mapController.camera.center;
    _zoomAnimation =
        Tween<double>(begin: currentZoom, end: targetZoom).animate(
          CurvedAnimation(
            parent: _zoomAnimController,
            curve: Curves.easeOutCubic,
          ),
        )..addListener(() {
          _mapController.move(center, _zoomAnimation!.value);
        });

    _zoomAnimController
      ..reset()
      ..forward();
  }

  void _animatedMoveTo(LatLng destination, double destZoom) {
    _moveAnimController?.dispose();
    final camera = _mapController.camera;
    final latTween = Tween<double>(
      begin: camera.center.latitude,
      end: destination.latitude,
    );
    final lngTween = Tween<double>(
      begin: camera.center.longitude,
      end: destination.longitude,
    );
    final zoomTween = Tween<double>(begin: camera.zoom, end: destZoom);

    final controller = AnimationController(
      duration: const Duration(milliseconds: 900),
      vsync: this,
    );
    _moveAnimController = controller;
    final animation = CurvedAnimation(
      parent: controller,
      curve: Curves.easeInOutCubic,
    );

    animation.addListener(() {
      if (!mounted) return;
      _mapController.move(
        LatLng(latTween.evaluate(animation), lngTween.evaluate(animation)),
        zoomTween.evaluate(animation),
      );
    });
    animation.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        if (_moveAnimController == controller) {
          _moveAnimController = null;
        }
        controller.dispose();
      }
    });

    controller.forward();
  }

  Future<void> _detectLocation({bool announceError = false}) async {
    if (_locating) return;
    setState(() => _locating = true);

    String? error;
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        error = 'Layanan lokasi (GPS) tidak aktif.';
      } else {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          error = 'Izin lokasi ditolak.';
        } else {
          final position = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              timeLimit: Duration(seconds: 12),
            ),
          );
          final point = LatLng(position.latitude, position.longitude);
          if (mounted) {
            setState(() => _myLocation = point);
            _animatedMoveTo(point, 14);
          }
        }
      }
    } catch (_) {
      error = 'Tidak dapat mendeteksi lokasi saat ini.';
    }

    if (mounted) {
      setState(() => _locating = false);
      if (error != null && announceError) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error)));
      }
    }
  }

  void _showDetail(WaterAsset asset) {
    final userPoint = _myLocation ?? _nearbyCenterPoint;
    final double? distanceMeters =
        (userPoint != null && asset.hasValidCoordinates)
        ? MapGeoService.distanceMetersBetween(
            userPoint,
            LatLng(asset.lat, asset.lng),
          )
        : null;

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AssetDetailSheet(
        asset: asset,
        distanceMeters: distanceMeters,
        expandedInitially: false,
        onNavigate: asset.hasValidCoordinates
            ? () => _startRouteTo(asset)
            : null,
      ),
    );
  }

  Future<LatLng> _resolveUserLocation({
    required List<WaterAsset> fallbackAssets,
  }) async {
    if (_myLocation != null) return _myLocation!;

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      final permission = await Geolocator.checkPermission();
      final granted =
          permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
      if (serviceEnabled && granted) {
        final lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown != null) {
          final point = LatLng(lastKnown.latitude, lastKnown.longitude);
          if (mounted) setState(() => _myLocation = point);
          return point;
        }
        final current = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 5),
          ),
        );
        final point = LatLng(current.latitude, current.longitude);
        if (mounted) setState(() => _myLocation = point);
        return point;
      }
    } catch (_) {
      // Fall back to simulated user coordinate below.
    }

    // Fallback when GPS is unavailable (e.g. emulator / denied permission):
    // place simulated user coordinate near loaded assets or camera center.
    LatLng simulatedOrigin = _mapController.camera.center;
    if (_currentZoom <= 7.0 && fallbackAssets.isNotEmpty) {
      final anchor = fallbackAssets.first;
      simulatedOrigin = const Distance().offset(
        LatLng(anchor.lat, anchor.lng),
        650,
        215,
      );
    }

    if (mounted) {
      setState(() => _myLocation = simulatedOrigin);
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'GPS tidak tersedia — menggunakan lokasi simulasi untuk pratinjau',
          ),
        ),
      );
    }
    return simulatedOrigin;
  }

  Future<void> _startUserNearbyMode() async {
    if (_nearbyLoading) return;
    _clearRouteState();
    setState(() => _nearbyLoading = true);

    final repository = context.read<WaterAssetRepository>();
    final validAssets = repository.allAssets
        .where((a) => a.hasValidCoordinates)
        .toList();

    final origin = await _resolveUserLocation(fallbackAssets: validAssets);
    if (!mounted) return;

    final matches = MapGeoService.findNearbyAssetsFromPoint(
      origin,
      validAssets,
      radiusKm: _nearbyRadiusKm,
    );

    setState(() {
      _nearbyLoading = false;
      _nearbyCenterPoint = origin;
      _nearbyMatches = matches;
      _focusedNearbyAsset = null;
      _showCategoryHint = false;
    });
    _fitToNearbyCircle(origin, _nearbyRadiusKm);
  }

  void _setNearbyRadius(double km) {
    final center = _nearbyCenterPoint;
    if (center == null) return;
    final repository = context.read<WaterAssetRepository>();
    final matches = MapGeoService.findNearbyAssetsFromPoint(
      center,
      repository.allAssets,
      radiusKm: km,
    );
    setState(() {
      _nearbyRadiusKm = km;
      _nearbyMatches = matches;
    });
    _fitToNearbyCircle(center, km);
  }

  void _clearNearbyMode() {
    if (_nearbyCenterPoint == null) return;
    setState(() {
      _nearbyCenterPoint = null;
      _nearbyMatches = const [];
      _focusedNearbyAsset = null;
    });
  }

  void _fitToNearbyCircle(LatLng center, double radiusKm) {
    final circlePoints = MapGeoService.buildGeodesicCircle(
      center,
      radiusKm * 1000,
      segments: 16,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(circlePoints),
            padding: const EdgeInsets.fromLTRB(48, 130, 48, 160),
          ),
        );
      } catch (_) {
        // Ignore if map controller isn't laid out yet (e.g. unit tests).
      }
    });
  }

  void _clearRouteState() {
    _navSimTimer?.cancel();
    _routeDestination = null;
    _routeOrigin = null;
    _routeResult = null;
    _routeLoading = false;
    _navigating = false;
    _navStepIndex = 0;
    _navAutoPlaying = false;
  }

  void _clearRouteMode() {
    if (_routeDestination == null) return;
    setState(_clearRouteState);
  }

  Future<void> _startRouteTo(WaterAsset asset) async {
    setState(() {
      _nearbyCenterPoint = null;
      _nearbyMatches = const [];
      _focusedNearbyAsset = null;
      _routeDestination = asset;
      _routeLoading = true;
      _routeResult = null;
      _navigating = false;
      _navStepIndex = 0;
      _navAutoPlaying = false;
      _showCategoryHint = false;
    });
    _navSimTimer?.cancel();

    final origin = await _resolveUserLocation(fallbackAssets: [asset]);
    if (!mounted || _routeDestination?.id != asset.id) return;
    setState(() => _routeOrigin = origin);

    final result = await MapGeoService.fetchRoute(origin, asset);
    if (!mounted || _routeDestination?.id != asset.id) return;

    setState(() {
      _routeResult = result;
      _routeLoading = false;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || result.points.length < 2) return;
      try {
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(result.points),
            padding: const EdgeInsets.fromLTRB(48, 120, 48, 180),
          ),
        );
      } catch (_) {}
    });
  }

  void _toggleTurnByTurnNavigation() {
    final result = _routeResult;
    if (result == null) return;
    if (_navigating) {
      _navSimTimer?.cancel();
      setState(() {
        _navigating = false;
        _navAutoPlaying = false;
      });
      return;
    }

    setState(() {
      _navigating = true;
      _navStepIndex = 0;
      _navAutoPlaying = false;
    });
    if (result.steps.isNotEmpty) {
      _animatedMoveTo(result.steps.first.location, 15.5);
    }
  }

  void _stepNavigation(int delta) {
    final steps = _routeResult?.steps;
    if (steps == null || steps.isEmpty) return;
    final nextIndex = (_navStepIndex + delta).clamp(0, steps.length - 1);
    setState(() => _navStepIndex = nextIndex);
    _animatedMoveTo(steps[nextIndex].location, 16);
  }

  void _toggleNavAutoPlay() {
    final steps = _routeResult?.steps;
    if (steps == null || steps.isEmpty) return;

    if (_navAutoPlaying) {
      _navSimTimer?.cancel();
      setState(() => _navAutoPlaying = false);
      return;
    }

    setState(() => _navAutoPlaying = true);
    _navSimTimer?.cancel();
    _navSimTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (!mounted || !_navigating || !_navAutoPlaying) {
        timer.cancel();
        return;
      }
      if (_navStepIndex >= steps.length - 1) {
        timer.cancel();
        setState(() => _navAutoPlaying = false);
        return;
      }
      _stepNavigation(1);
    });
  }

  Future<void> _openAssetSearch() async {
    final assets = context
        .read<WaterAssetRepository>()
        .allAssets
        .where((a) => a.hasValidCoordinates)
        .toList();
    final picked = await AssetSearchSheet.show(context, assets);
    if (picked == null || !mounted) return;
    _setMapMode(_MapMode.assets);
    setState(() {
      _searchedAsset = picked;
      _measuring = false;
    });
    final target = LatLng(picked.lat, picked.lng);
    final zoom = _mapController.camera.zoom < 15
        ? 15.0
        : _mapController.camera.zoom;
    _animatedMoveTo(target, zoom);
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (mounted) _showDetail(picked);
  }

  Future<void> _openExternalGoogleMaps() async {
    final dest = _routeDestination;
    if (dest == null) return;
    final ok = await MapGeoService.launchExternalGoogleMaps(
      LatLng(dest.lat, dest.lng),
      origin: _routeOrigin,
    );
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak dapat membuka aplikasi Google Maps.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final repository = context.watch<WaterAssetRepository>();
    // Bangun ulang saat login/logout (data aset berganti publik/privat).
    context.watch<AuthService>();
    final balaiFilter = _balaiFilter;
    final allAssets = repository.allAssets
        .where((a) => a.hasValidCoordinates)
        .where((a) => balaiFilter == null || _matchesBalai(a, balaiFilter))
        .toList();
    final selectedCategories = _selectedCategories;
    final showAssets =
        _mode == _MapMode.assets &&
        (balaiFilter != null || selectedCategories.isNotEmpty);
    final assets = !showAssets
        ? <WaterAsset>[]
        : allAssets
              .where(
                (a) =>
                    selectedCategories.isEmpty ||
                    selectedCategories.contains(a.category),
              )
              .toList();
    final gemsWells = _visibleGemsWells;
    final gemsFavorites = context.watch<GemsFavoritesStore>();
    final pendingZoomLayer = _pendingZoomLayer;

    final nearbyCenter = _nearbyCenterPoint;
    final nearbyIds = {
      for (final match in _nearbyMatches) match.asset.id,
    };
    final routeDest = _routeDestination;

    final displayedMap = <String, WaterAsset>{
      for (final asset in assets) asset.id: asset,
      if (_mode == _MapMode.assets && nearbyCenter != null)
        for (final match in _nearbyMatches) match.asset.id: match.asset,
      if (_mode == _MapMode.assets && routeDest != null)
        routeDest.id: routeDest,
      if (_mode == _MapMode.assets && _searchedAsset != null)
        _searchedAsset!.id: _searchedAsset!,
    };
    final displayedAssetsAll = displayedMap.values.toList();
    final paddedBounds = _viewportPaddedBounds;
    final displayedAssets = paddedBounds == null
        ? displayedAssetsAll
        : displayedAssetsAll.where((asset) {
            if (nearbyIds.contains(asset.id) ||
                routeDest?.id == asset.id ||
                _searchedAsset?.id == asset.id ||
                _focusedNearbyAsset?.id == asset.id) {
              return true;
            }
            return paddedBounds.contains(LatLng(asset.lat, asset.lng));
          }).toList();

    final hasNearbyOverlay = _mode == _MapMode.assets && nearbyCenter != null;
    final hasRouteOverlay = _mode == _MapMode.assets && routeDest != null;
    final bottomControlsOffset = hasRouteOverlay
        ? 140.0
        : hasNearbyOverlay
        ? 124.0
        : 0.0;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset(
              'assets/images/logo_siatab.png',
              key: const Key('logo_siatab_map'),
              height: 24,
              fit: BoxFit.contain,
              semanticLabel: 'SIATAB',
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Sistem Informasi Air Tanah & Air Baku',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textMuted,
                  height: 1.15,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('map_asset_search'),
            tooltip: 'Cari aset',
            icon: const Icon(Icons.search_rounded),
            onPressed: _openAssetSearch,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: _MapModeSwitch(mode: _mode, onChanged: _setMapMode),
        ),
      ),
      body: _resolvingInitialView
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                FlutterMap(
                  key: ValueKey('siatab-map-$_mapReloadToken'),
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _initialCenter,
                    initialZoom: _initialZoom,
                    minZoom: _minZoom,
                    maxZoom: _maxZoom,
                    onMapReady: () => _updateViewportBoundsIfNeeded(force: true),
                    onMapEvent: _onMapEvent,
                    onTap: (tapPosition, point) {
                      if (_measuring) {
                        _addMeasurePoint(point);
                        return;
                      }
                      // flutter_map's hitNotifier only reports the topmost
                      // layer at a point, so with 2 active overlapping
                      // layers the lower one never gets a hit. Test the
                      // tapped point against every active layer's already
                      // -fetched features ourselves instead, keeping the
                      // smallest feature per layer (e.g. CAT's wide "NON
                      // CAT" catch-all shouldn't shadow a specific zone).
                      final bestPerLayer =
                          <ThematicLayer, MapBoundaryFeature>{};
                      for (final layer in ThematicLayer.values) {
                        if (_activeLayers[layer] != true) continue;
                        for (final feature
                            in _boundaryFeatures[layer] ?? const []) {
                          if (!_featureContains(feature, point)) continue;
                          final current = bestPerLayer[layer];
                          if (current == null ||
                              feature.boundingBoxArea <
                                  current.boundingBoxArea) {
                            bestPerLayer[layer] = feature;
                          }
                        }
                      }
                      // Tandai titik yang diketuk; koordinat & elevasinya
                      // selalu ditampilkan, termasuk di dalam area layer.
                      setState(() => _pickedPoint = point);
                      if (bestPerLayer.isNotEmpty) {
                        _showBoundaryDetail(
                          bestPerLayer.values.toList(),
                          point,
                        );
                      } else {
                        // No active thematic layer covers this point -
                        // fall back to plain coordinate + elevation lookup.
                        _showCoordinateDetail(point);
                      }
                    },
                  ),
                  children: [
                    TileLayer(
                      key: ValueKey('basemap-${_baseMapStyle.name}'),
                      urlTemplate: _baseMapStyle.urlTemplate,
                      userAgentPackageName: 'com.siatab.siatab_mobile',
                      // Batasi tile yang disimpan agar tidak menghabiskan
                      // memori saat peta digeser/zoom di perangkat low-RAM.
                      keepBuffer: 1,
                      panBuffer: 1,
                      errorTileCallback: (tile, error, stackTrace) {
                        // Offline: biarkan tile kosong, jangan lempar error.
                      },
                    ),
                    if (_baseMapStyle == BaseMapStyle.satellite &&
                        _satelliteLabels)
                      TileLayer(
                        key: const ValueKey('basemap-sat-labels'),
                        urlTemplate:
                            'https://services.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}',
                        userAgentPackageName: 'com.siatab.siatab_mobile',
                        errorTileCallback: (tile, error, stackTrace) {
                          // Offline: abaikan label tambahan jika gagal dimuat.
                        },
                      ),
                    for (final layer in ThematicLayer.values)
                      if (_activeLayers[layer] == true &&
                          (_boundaryFeatures[layer]?.isNotEmpty ?? false))
                        PolygonLayer<MapBoundaryFeature>(
                          key: ValueKey(
                            'poly-${layer.name}-$_layerRevision-'
                            '${_boundaryFeatures[layer]!.length}',
                          ),
                          polygons: [
                            for (final feature in _boundaryFeatures[layer]!)
                              for (final ring in feature.rings)
                                Polygon<MapBoundaryFeature>(
                                  points: ring,
                                  color: _fillColorFor(feature),
                                  borderColor: _borderColorFor(feature),
                                  borderStrokeWidth: layer.borderWidth,
                                  hitValue: feature,
                                ),
                          ],
                        ),
                    if (_mode == _MapMode.assets && nearbyCenter != null) ...[
                      CircleLayer(
                        circles: [
                          CircleMarker(
                            point: nearbyCenter,
                            radius: _nearbyRadiusKm * 1000,
                            useRadiusInMeter: true,
                            color: AppColors.accentBlue.withValues(alpha: 0.12),
                            borderStrokeWidth: 0,
                          ),
                        ],
                      ),
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: MapGeoService.buildGeodesicCircle(
                              nearbyCenter,
                              _nearbyRadiusKm * 1000,
                            ),
                            color: AppColors.accentBlue,
                            strokeWidth: 2.2,
                            pattern: StrokePattern.dashed(
                              segments: const [10, 6],
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (_mode == _MapMode.assets &&
                        _routeResult != null &&
                        _routeResult!.points.length >= 2)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: _routeResult!.points,
                            color: const Color(0xFF1D4ED8),
                            strokeWidth: 8,
                          ),
                          Polyline(
                            points: _routeResult!.points,
                            color: const Color(0xFF3B82F6),
                            strokeWidth: 4.5,
                          ),
                        ],
                      ),
                    MarkerClusterLayerWidget(
                      options: MarkerClusterLayerOptions(
                        maxClusterRadius: 65,
                        disableClusteringAtZoom: 16,
                        spiderfyCluster: false,
                        size: const Size(42, 42),
                        alignment: Alignment.center,
                        markers: _mode == _MapMode.assets
                            ? [
                                for (final asset in displayedAssets)
                                  Marker(
                                    point: LatLng(asset.lat, asset.lng),
                                    width: 52,
                                    height: 56,
                                    alignment: Alignment.topCenter,
                                    child: GestureDetector(
                                      onTap: _measuring
                                          ? () => _addMeasurePoint(
                                              LatLng(asset.lat, asset.lng),
                                            )
                                          : () => _showDetail(asset),
                                      child: _MapPin(
                                        asset: asset,
                                        isSelectedCenter:
                                            _focusedNearbyAsset?.id ==
                                                asset.id ||
                                            routeDest?.id == asset.id,
                                        isNearbyHighlighted:
                                            nearbyIds.contains(asset.id),
                                      ),
                                    ),
                                  ),
                              ]
                            : [
                                for (final well in gemsWells)
                                  Marker(
                                    point: LatLng(
                                      well.latitude!,
                                      well.longitude!,
                                    ),
                                    width: 42,
                                    height: 48,
                                    alignment: Alignment.topCenter,
                                    child: GestureDetector(
                                      onTap: () => _showGemsDetail(well),
                                      child: _GemsMapPin(
                                        well: well,
                                        favorite: gemsFavorites.contains(
                                          well.kodeIntegrasi,
                                        ),
                                        liveState: well.liveStateAt(
                                          _gemsSnapshot?.referenceTime ??
                                              DateTime.now(),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                        builder: (context, markers) {
                          return Container(
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.2),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '${markers.length}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    if (_mode == _MapMode.assets &&
                        _routeOrigin != null &&
                        _routeOrigin != _myLocation)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _routeOrigin!,
                            width: 24,
                            height: 24,
                            child: const _MyLocationDot(),
                          ),
                        ],
                      ),
                    if (_myLocation != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _myLocation!,
                            width: 26,
                            height: 26,
                            child: const _MyLocationDot(),
                          ),
                        ],
                      ),
                    if (_pickedPoint != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _pickedPoint!,
                            width: 36,
                            height: 36,
                            alignment: Alignment.topCenter,
                            child: const Icon(
                              Icons.pin_drop_rounded,
                              color: AppColors.primary,
                              size: 36,
                            ),
                          ),
                        ],
                      ),
                    if (_measureLines.isNotEmpty)
                      PolylineLayer(
                        polylines: [
                          for (final line in _measureLines)
                            Polyline(
                              points: [line.$1, line.$2],
                              color: AppColors.primary,
                              strokeWidth: 3,
                              pattern: StrokePattern.dashed(
                                segments: const [10, 6],
                              ),
                            ),
                        ],
                      ),
                    if (_measureLines.isNotEmpty)
                      MarkerLayer(
                        markers: [
                          for (final line in _measureLines) ...[
                            Marker(
                              point: line.$1,
                              width: 14,
                              height: 14,
                              child: const _MeasurePointDot(),
                            ),
                            Marker(
                              point: line.$2,
                              width: 14,
                              height: 14,
                              child: const _MeasurePointDot(),
                            ),
                            Marker(
                              point: LatLng(
                                (line.$1.latitude + line.$2.latitude) / 2,
                                (line.$1.longitude + line.$2.longitude) / 2,
                              ),
                              width: 90,
                              height: 26,
                              child: _MeasureDistanceLabel(
                                meters: _lineDistanceMeters(line),
                              ),
                            ),
                          ],
                        ],
                      ),
                    if (_measureStart != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _measureStart!,
                            width: 14,
                            height: 14,
                            child: const _MeasurePointDot(),
                          ),
                        ],
                      ),
                  ],
                ),
                if (_mode == _MapMode.assets &&
                    !_navigating &&
                    !hasNearbyOverlay)
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeInOutCubic,
                    left: 16,
                    right: 16,
                    top: _showFilterBar ? 12 : -70,
                    child: IgnorePointer(
                      ignoring: !_showFilterBar,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 220),
                        opacity: _showFilterBar ? 1 : 0,
                        child: _FilterBar(
                          value: _selectedCategories,
                          balaiName: _balaiFilter,
                          onClearBalai: _shellController.clearBalaiFilter,
                          onToggle: _toggleCategory,
                          onReset: _clearCategoryFilter,
                        ),
                      ),
                    ),
                  ),
                if (hasNearbyOverlay)
                  Positioned(
                    left: 16,
                    right: 16,
                    top: 12,
                    child: NearbyRadiusBar(
                      radiusKm: _nearbyRadiusKm,
                      matchCount: _nearbyMatches.length,
                      onRadiusChanged: _setNearbyRadius,
                      onClose: _clearNearbyMode,
                    ),
                  ),
                if (hasRouteOverlay &&
                    _navigating &&
                    _routeResult != null &&
                    _routeResult!.steps.isNotEmpty)
                  Positioned(
                    left: 16,
                    right: 16,
                    top: 12,
                    child: TurnByTurnBanner(
                      steps: _routeResult!.steps,
                      currentIndex: _navStepIndex,
                      autoPlaying: _navAutoPlaying,
                      onPrev: () => _stepNavigation(-1),
                      onNext: () => _stepNavigation(1),
                      onToggleAuto: _toggleNavAutoPlay,
                      onStop: _toggleTurnByTurnNavigation,
                    ),
                  ),
                if (_mode == _MapMode.gems)
                  Positioned(
                    left: 16,
                    right: 16,
                    top: 12,
                    child: _GemsPanel(
                      snapshot: _gemsSnapshot,
                      loading: _gemsLoading,
                      error: _gemsError,
                      filter: _gemsSensorFilter,
                      onFilterChanged: (value) =>
                          setState(() => _gemsSensorFilter = value),
                      onOpenSummary: _openGemsStatusSummary,
                      onRefresh: () {
                        // Remount peta juga supaya error build FlutterMap
                        // (mis. saat kehabisan memori) bisa pulih.
                        setState(() => _mapReloadToken++);
                        _loadGems(force: true);
                      },
                    ),
                  ),
                if (_mode == _MapMode.assets &&
                    !hasNearbyOverlay &&
                    !hasRouteOverlay)
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeInOutCubic,
                    left: 16,
                    right: 16,
                    top: _showFilterBar ? 80 : 12,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!_measuring) ...[
                          Align(
                            alignment: Alignment.centerLeft,
                            child: FindNearbyFloatingPill(
                              loading: _nearbyLoading,
                              onTap: _startUserNearbyMode,
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (_measuring) ...[
                          _MeasureBanner(hasStart: _measureStart != null),
                          const SizedBox(height: 8),
                        ],
                        if (pendingZoomLayer != null) ...[
                          _ZoomHintBanner(
                            layer: pendingZoomLayer,
                            onZoomToMin: () => _animatedMoveTo(
                              _mapController.camera.center,
                              pendingZoomLayer.minZoom,
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (_selectedCategories.isEmpty &&
                            _balaiFilter == null &&
                            _showCategoryHint) ...[
                          const _SelectCategoryHint(),
                          const SizedBox(height: 8),
                        ],
                        if (_anyBoundaryLoading) ...[
                          const Align(
                            alignment: Alignment.centerLeft,
                            child: _LoadingBanner(text: 'Memuat layer...'),
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (_boundaryError != null)
                          _BoundaryErrorBanner(
                            message: _boundaryError!,
                            onDismiss: () =>
                                setState(() => _boundaryError = null),
                          ),
                      ],
                    ),
                  ),
                if (_mode == _MapMode.assets && repository.isInitialLoading)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16,
                    child: _LoadingBanner(
                      text: 'Memuat data infrastruktur air...',
                    ),
                  )
                else if (_mode == _MapMode.assets &&
                    repository.errorMessage != null &&
                    repository.allAssets.isEmpty)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16,
                    child: _ErrorBanner(
                      message: repository.errorMessage!,
                      onRetry: () => repository.loadInitial(),
                    ),
                  )
                else if (_mode == _MapMode.assets &&
                    !hasNearbyOverlay &&
                    !hasRouteOverlay &&
                    (_selectedCategories.isNotEmpty ||
                        _balaiFilter != null))
                  Positioned(
                    left: 16,
                    bottom: 16,
                    child: _Legend(selected: _selectedCategories),
                  ),
                if (hasNearbyOverlay)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 14,
                    child: NearbyAssetsCarousel(
                      matches: _nearbyMatches,
                      radiusKm: _nearbyRadiusKm,
                      onSelect: (asset) {
                        setState(() => _focusedNearbyAsset = asset);
                        _animatedMoveTo(LatLng(asset.lat, asset.lng), 15.5);
                        _showDetail(asset);
                      },
                    ),
                  ),
                if (hasRouteOverlay)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: RouteSummaryCard(
                      destination: routeDest,
                      route: _routeResult,
                      loading: _routeLoading,
                      navigating: _navigating,
                      onStartNavigation: _toggleTurnByTurnNavigation,
                      onOpenExternalMaps: _openExternalGoogleMaps,
                      onClose: _clearRouteMode,
                    ),
                  ),
                if (_mode == _MapMode.gems)
                  Positioned(left: 16, bottom: 16, child: _GemsLegend()),
                Positioned(
                  right: 16,
                  bottom: 117 + bottomControlsOffset,
                  child: _LocateMeButton(
                    loading: _locating,
                    onTap: () => _detectLocation(announceError: true),
                  ),
                ),
                Positioned(
                  right: 16,
                  bottom: 16 + bottomControlsOffset,
                  child: _ZoomControls(
                    onZoomIn: () => _animateZoom(1),
                    onZoomOut: () => _animateZoom(-1),
                  ),
                ),
                if (_mode == _MapMode.assets)
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeInOutCubic,
                    right: _showMapTools ? 16 : -60,
                    bottom: 229 + bottomControlsOffset,
                    child: IgnorePointer(
                      ignoring: !_showMapTools,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 180),
                        opacity: _showMapTools ? 1 : 0,
                        child: _MapToolsColumn(
                          onReset: _resetMapView,
                          onBaseMap: _openBaseMapPicker,
                          isSatelliteOrCustom:
                              _baseMapStyle != BaseMapStyle.street,
                          onLayers: _openLayerPicker,
                          anyLayerActive: _anyLayerActive,
                          showFilterBar: _showFilterBar,
                          onToggleFilterBar: () =>
                              setState(() => _showFilterBar = !_showFilterBar),
                          measuring: _measuring,
                          onToggleMeasuring: () => setState(() {
                            _measuring = !_measuring;
                            _measureStart = null;
                            _measureLines.clear();
                          }),
                        ),
                      ),
                    ),
                  ),
                if (_mode == _MapMode.assets)
                  Positioned(
                    right: 16,
                    bottom: 173 + bottomControlsOffset,
                    child: _MapToolsToggle(
                      expanded: _showMapTools,
                      onTap: () =>
                          setState(() => _showMapTools = !_showMapTools),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _MapToolsToggle extends StatelessWidget {
  const _MapToolsToggle({required this.expanded, required this.onTap});

  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Icon(
            expanded ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
            size: 22,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }
}

class _MapToolsColumn extends StatelessWidget {
  const _MapToolsColumn({
    required this.onReset,
    required this.onBaseMap,
    required this.isSatelliteOrCustom,
    required this.onLayers,
    required this.anyLayerActive,
    required this.showFilterBar,
    required this.onToggleFilterBar,
    required this.measuring,
    required this.onToggleMeasuring,
  });

  final VoidCallback onReset;
  final VoidCallback onBaseMap;
  final bool isSatelliteOrCustom;
  final VoidCallback onLayers;
  final bool anyLayerActive;
  final bool showFilterBar;
  final VoidCallback onToggleFilterBar;
  final bool measuring;
  final VoidCallback onToggleMeasuring;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _MapToolButton(
          icon: Icons.restart_alt_rounded,
          active: false,
          tooltip: 'Reset tampilan peta',
          onTap: onReset,
        ),
        const SizedBox(height: 8),
        _MapToolButton(
          icon: Icons.satellite_alt_rounded,
          active: isSatelliteOrCustom,
          tooltip: 'Layer peta dasar (Standar / Satelit)',
          onTap: onBaseMap,
        ),
        const SizedBox(height: 8),
        _MapToolButton(
          icon: Icons.layers_rounded,
          active: anyLayerActive,
          tooltip: 'Layer peta tematik',
          onTap: onLayers,
        ),
        const SizedBox(height: 8),
        _MapToolButton(
          icon: showFilterBar
              ? Icons.filter_alt_rounded
              : Icons.filter_alt_off_rounded,
          active: showFilterBar,
          tooltip: 'Tampilkan/sembunyikan filter',
          onTap: onToggleFilterBar,
        ),
        const SizedBox(height: 8),
        _MapToolButton(
          icon: Icons.straighten_rounded,
          active: measuring,
          tooltip: 'Ukur jarak garis lurus',
          onTap: onToggleMeasuring,
        ),
      ],
    );
  }
}

class _BaseMapOptionCard extends StatelessWidget {
  const _BaseMapOptionCard({
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final BaseMapStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppDecorations.card(
        color: selected ? AppColors.accentBlueSoft : AppColors.card,
        radius: 14,
        borderColor: selected ? AppColors.accentBlue : AppColors.cardBorder,
        borderWidth: selected ? 1.6 : 1,
        boxShadow: const [],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.accentBlue.withValues(alpha: 0.14)
                        : AppColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    style.icon,
                    size: 21,
                    color: selected
                        ? AppColors.accentBlue
                        : AppColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        style.label,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        style.subtitle,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected
                      ? AppColors.accentBlue
                      : AppColors.cardBorder,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MapToolButton extends StatelessWidget {
  const _MapToolButton({
    required this.icon,
    required this.active,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final bool active;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Icon(
              icon,
              size: 20,
              color: active ? AppColors.primary : const Color(0xFF7B93A0),
            ),
          ),
        ),
      ),
    );
  }
}

class _LocateMeButton extends StatelessWidget {
  const _LocateMeButton({required this.loading, required this.onTap});

  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: loading ? null : onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: AppColors.primary,
                  ),
                )
              : const Icon(
                  Icons.my_location_rounded,
                  size: 20,
                  color: AppColors.primary,
                ),
        ),
      ),
    );
  }
}

class _MyLocationDot extends StatefulWidget {
  const _MyLocationDot();

  @override
  State<_MyLocationDot> createState() => _MyLocationDotState();
}

class _MyLocationDotState extends State<_MyLocationDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        final t = _pulseController.value;
        final scale = 0.75 + 0.55 * t;
        final opacity = (1.0 - t) * 0.45;
        return Stack(
          alignment: Alignment.center,
          children: [
            Transform.scale(
              scale: scale,
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: AppColors.accentBlue.withValues(alpha: opacity),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            child!,
          ],
        );
      },
      child: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          color: AppColors.accentBlue,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.5),
          boxShadow: [
            BoxShadow(
              color: AppColors.accentBlue.withValues(alpha: 0.4),
              blurRadius: 6,
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoomControls extends StatelessWidget {
  const _ZoomControls({required this.onZoomIn, required this.onZoomOut});

  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ZoomButton(icon: Icons.add_rounded, onTap: onZoomIn),
            const Divider(height: 1, thickness: 1, color: Color(0xFFE4EBEF)),
            _ZoomButton(icon: Icons.remove_rounded, onTap: onZoomOut),
          ],
        ),
      ),
    );
  }
}

class _ZoomButton extends StatelessWidget {
  const _ZoomButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, size: 20, color: AppColors.primary),
        ),
      ),
    );
  }
}

class _MapModeSwitch extends StatelessWidget {
  const _MapModeSwitch({required this.mode, required this.onChanged});

  final _MapMode mode;
  final ValueChanged<_MapMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final options = <(_MapMode, String, IconData)>[
      (_MapMode.assets, 'Infrastruktur', Icons.public_rounded),
      (_MapMode.gems, 'GeMS', Icons.sensors_rounded),
    ];

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          for (final option in options)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(option.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: option.$1 == mode
                        ? AppColors.primary
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        option.$3,
                        size: 16,
                        color: option.$1 == mode
                            ? Colors.white
                            : const Color(0xFF7B93A0),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        option.$2,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: option.$1 == mode
                              ? Colors.white
                              : const Color(0xFF4C6470),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GemsMapPin extends StatelessWidget {
  const _GemsMapPin({
    required this.well,
    required this.liveState,
    this.favorite = false,
  });

  final GemsWell well;
  final GemsLiveState liveState;
  final bool favorite;

  @override
  Widget build(BuildContext context) {
    final icon = well.sensors.length == 1
        ? well.sensors.first.icon
        : Icons.sensors_rounded;

    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: liveState.color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.2),
        boxShadow: [
          BoxShadow(
            color: liveState.color.withValues(alpha: 0.4),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: favorite
          ? Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Icon(icon, color: Colors.white, size: 15),
                const Positioned(
                  right: -7,
                  top: -7,
                  child: Icon(
                    Icons.star_rounded,
                    size: 16,
                    color: Color(0xFFF5B301),
                    shadows: [Shadow(color: Colors.white, blurRadius: 3)],
                  ),
                ),
              ],
            )
          : Icon(icon, color: Colors.white, size: 15),
    );
  }
}

class _GemsPanel extends StatelessWidget {
  const _GemsPanel({
    required this.snapshot,
    required this.loading,
    required this.error,
    required this.filter,
    required this.onFilterChanged,
    required this.onRefresh,
    required this.onOpenSummary,
  });

  final VoidCallback onOpenSummary;
  final GemsSnapshot? snapshot;
  final bool loading;
  final String? error;
  final GemsSensorType? filter;
  final ValueChanged<GemsSensorType?> onFilterChanged;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final wells = snapshot?.wellsWithCoordinates ?? const <GemsWell>[];
    final visible = filter == null
        ? wells
        : wells.where((well) => well.sensors.contains(filter)).toList();
    final reference = snapshot?.referenceTime ?? DateTime.now();
    final online = visible
        .where((well) => well.liveStateAt(reference) == GemsLiveState.online)
        .length;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.sensors_rounded,
                  size: 18,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'GeMS — Sumur Terpantau',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF10262E),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      snapshot == null
                          ? (loading ? 'Memuat data GeMS...' : 'Belum ada data')
                          : '${visible.length} sumur • $online aktif',
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: Color(0xFF7B93A0),
                      ),
                    ),
                  ],
                ),
              ),
              if (loading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                )
              else
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, size: 19),
                  tooltip: 'Muat ulang data GeMS',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  onPressed: onRefresh,
                ),
            ],
          ),
          if (error != null) ...[
            const SizedBox(height: 6),
            Text(
              error!,
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.tidakAktif,
              ),
            ),
          ],
          const SizedBox(height: 7),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _GemsFilterChip(
                  label: 'Semua',
                  selected: filter == null,
                  onTap: () => onFilterChanged(null),
                ),
                for (final type in GemsSensorType.values)
                  _GemsFilterChip(
                    label: type.shortLabel,
                    icon: type.icon,
                    selected: filter == type,
                    onTap: () => onFilterChanged(filter == type ? null : type),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          InkWell(
            key: const Key('gems_open_status_summary'),
            borderRadius: BorderRadius.circular(10),
            onTap: onOpenSummary,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.fact_check_rounded,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Status harian AGLR & alat dipantau',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GemsFilterChip extends StatelessWidget {
  const _GemsFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.surfaceAlt,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 13,
                  color: selected ? Colors.white : const Color(0xFF4C6470),
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : const Color(0xFF4C6470),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GemsLegend extends StatelessWidget {
  const _GemsLegend();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final state in GemsLiveState.values) ...[
            if (state != GemsLiveState.values.first) const SizedBox(width: 10),
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: state.color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              state.label,
              style: const TextStyle(fontSize: 10, color: Color(0xFF4C6470)),
            ),
          ],
        ],
      ),
    );
  }
}

class _MapPin extends StatelessWidget {
  const _MapPin({
    required this.asset,
    this.isSelectedCenter = false,
    this.isNearbyHighlighted = false,
  });

  final WaterAsset asset;
  final bool isSelectedCenter;
  final bool isNearbyHighlighted;

  @override
  Widget build(BuildContext context) {
    final color = asset.category.color;
    final haloColor = isSelectedCenter
        ? AppColors.primary
        : isNearbyHighlighted
        ? AppColors.accentBlue
        : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: isSelectedCenter ? 40 : 34,
          height: isSelectedCenter ? 40 : 34,
          decoration: BoxDecoration(
            color: haloColor != null
                ? haloColor.withValues(alpha: 0.22)
                : Colors.transparent,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Container(
            width: isSelectedCenter ? 32 : 30,
            height: isSelectedCenter ? 32 : 30,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: haloColor ?? Colors.white,
                width: haloColor != null ? 2.6 : 2.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: (haloColor ?? color).withValues(alpha: 0.45),
                  blurRadius: haloColor != null ? 10 : 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              asset.category.icon,
              color: Colors.white,
              size: isSelectedCenter ? 16 : 14,
            ),
          ),
        ),
      ],
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.value,
    required this.onToggle,
    this.onReset,
    this.balaiName,
    this.onClearBalai,
  });

  final Set<AssetCategory> value;
  final ValueChanged<AssetCategory> onToggle;
  final VoidCallback? onReset;
  final String? balaiName;
  final VoidCallback? onClearBalai;

  @override
  Widget build(BuildContext context) {
    final activeBalai = balaiName;
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            if (activeBalai != null && activeBalai.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: GestureDetector(
                  onTap: onClearBalai,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.account_balance_rounded,
                          size: 14,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          activeBalai,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.close_rounded,
                          size: 14,
                          color: AppColors.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
            ],
            if (value.isNotEmpty) ...[
              _resetChip(),
              const SizedBox(width: 4),
            ],
            for (final category in AssetCategory.values)
              _chip(context, category.label, category),
          ],
        ),
      ),
    );
  }

  Widget _resetChip() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: GestureDetector(
        onTap: onReset,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
          decoration: BoxDecoration(
            color: AppColors.surfaceAlt,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Text(
            'Reset (${value.length})',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF4C6470),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, String label, AssetCategory category) {
    final selected = value.contains(category);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: GestureDetector(
        onTap: () => onToggle(category),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : const Color(0xFF4C6470),
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({this.selected = const <AssetCategory>{}});

  final Set<AssetCategory> selected;

  @override
  Widget build(BuildContext context) {
    final categories = selected.isEmpty
        ? AssetCategory.values
        : AssetCategory.values.where(selected.contains).toList();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final category in categories) ...[
            _LegendRow(color: category.color, label: category.label),
            if (category != categories.last) const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: Color(0xFF4C6470),
          ),
        ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.tidakAktifSoft),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.tidakAktif,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: Color(0xFF4C6470),
              ),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Coba Lagi')),
        ],
      ),
    );
  }
}

class _SelectCategoryHint extends StatelessWidget {
  const _SelectCategoryHint();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.touch_app_outlined,
              size: 18,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Pilih kategori di atas untuk menampilkan titik di peta',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                height: 1.35,
                color: Color(0xFF4C6470),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoomHintBanner extends StatelessWidget {
  const _ZoomHintBanner({required this.layer, required this.onZoomToMin});

  final ThematicLayer layer;
  final VoidCallback onZoomToMin;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.zoom_in_rounded, size: 18, color: Color(0xFF7B93A0)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Perbesar peta untuk melihat ${layer.label}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFF4C6470),
              ),
            ),
          ),
          const SizedBox(width: 6),
          TextButton(
            onPressed: onZoomToMin,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              backgroundColor: AppColors.primary.withValues(alpha: 0.08),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              'Zoom ke level ${layer.minZoom.toInt()}',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BoundaryErrorBanner extends StatelessWidget {
  const _BoundaryErrorBanner({
    required this.message,
    required this.onDismiss,
  });

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.tidakAktifSoft),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(
            Icons.layers_clear_rounded,
            size: 18,
            color: AppColors.tidakAktif,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFF4C6470),
              ),
            ),
          ),
          IconButton(
            onPressed: onDismiss,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: const Icon(
              Icons.close_rounded,
              size: 18,
              color: Color(0xFF7B93A0),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatMeters(double meters) {
  return meters >= 1000
      ? '${(meters / 1000).toStringAsFixed(2)} km'
      : '${meters.toStringAsFixed(0)} m';
}

class _MeasureBanner extends StatelessWidget {
  const _MeasureBanner({required this.hasStart});

  final bool hasStart;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(
            Icons.straighten_rounded,
            size: 18,
            color: AppColors.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              hasStart
                  ? 'Tap titik kedua untuk selesai mengukur'
                  : 'Tap titik di peta untuk mulai mengukur jarak',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFF4C6470),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MeasurePointDot extends StatelessWidget {
  const _MeasurePointDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.primary,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.5),
      ),
    );
  }
}

class _MeasureDistanceLabel extends StatelessWidget {
  const _MeasureDistanceLabel({required this.meters});

  final double meters;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 6,
            ),
          ],
        ),
        child: Text(
          _formatMeters(meters),
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }
}

class _LoadingBanner extends StatelessWidget {
  const _LoadingBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            text,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: Color(0xFF4C6470),
            ),
          ),
        ],
      ),
    );
  }
}

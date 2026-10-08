import 'dart:async';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:provider/provider.dart';

import '../../../data/map_theme_api_client.dart';
import '../../../data/water_asset_repository.dart';
import '../../../models/map_boundary.dart';
import '../../../models/water_asset.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/shared/asset_detail_sheet.dart';
import '../shared/boundary_detail_sheet.dart';
import '../shared/coordinate_detail_sheet.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with TickerProviderStateMixin {
  static const _indonesiaCenter = LatLng(-2.5, 118.0);
  static const _minZoom = 3.0;
  static const _maxZoom = 18.0;

  final MapController _mapController = MapController();
  late final AnimationController _zoomAnimController;
  Animation<double>? _zoomAnimation;

  AssetCategory? _filter;
  LatLng? _myLocation;
  bool _locating = false;
  LatLng? _pickedPoint;
  bool _resolvingInitialView = true;
  LatLng _initialCenter = _indonesiaCenter;
  double _initialZoom = 5;
  double _currentZoom = 5;
  bool _showFilterBar = true;
  bool _showMapTools = false;
  bool _showCategoryHint = true;
  Timer? _categoryHintTimer;
  bool _measuring = false;
  LatLng? _measureStart;
  final List<(LatLng, LatLng)> _measureLines = [];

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
  final Map<String, List<MapBoundaryFeature>> _boundaryCache = {};
  Timer? _boundaryDebounce;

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

  ThematicLayer? get _pendingZoomLayer {
    for (final layer in ThematicLayer.values) {
      if (_activeLayers[layer] == true && _currentZoom < layer.minZoom) {
        return layer;
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _mapThemeApiClient = context.read<MapThemeApiClient>();
    _zoomAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    _categoryHintTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _showCategoryHint = false);
    });
    _resolveInitialView();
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
    }
    _detectLocation();
  }

  @override
  void dispose() {
    _boundaryDebounce?.cancel();
    _categoryHintTimer?.cancel();
    _zoomAnimController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  static const _maxActiveLayers = 2;

  int get _activeLayerCount => _activeLayers.values.where((v) => v).length;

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
    setState(() => _activeLayers[layer] = turningOn);
    if (turningOn) {
      _scheduleBoundaryRefresh(immediate: true);
    }
    return true;
  }

  void _onMapEvent(MapEvent event) {
    final zoom = _mapController.camera.zoom;
    if ((zoom - _currentZoom).abs() > 0.01) {
      setState(() => _currentZoom = zoom);
    }
    if (!_anyLayerActive) return;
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
    final zoom = _mapController.camera.zoom;
    final bounds = _mapController.camera.visibleBounds;
    final bbox = [bounds.west, bounds.south, bounds.east, bounds.north];

    for (final layer in ThematicLayer.values) {
      if (_activeLayers[layer] != true) continue;

      if (zoom < layer.minZoom) {
        if (_boundaryFeatures[layer]?.isNotEmpty ?? false) {
          setState(() => _boundaryFeatures[layer] = const []);
        }
        continue;
      }

      final key =
          '${layer.name}:${bbox.map((v) => v.toStringAsFixed(3)).join(',')}';
      final cached = _boundaryCache[key];
      if (cached != null) {
        if (mounted) setState(() => _boundaryFeatures[layer] = cached);
        continue;
      }

      if (mounted) setState(() => _boundaryLoading[layer] = true);

      try {
        final geojson = await _mapThemeApiClient.fetchGeoJson(
          layer.apiPath,
          bbox: bbox,
        );
        final features = await compute(
          parseBoundaryGeoJson,
          ParseBoundaryArgs(geojson: geojson, layer: layer),
        );
        _boundaryCache[key] = features;
        if (mounted) setState(() => _boundaryFeatures[layer] = features);
      } on MapThemeException catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(e.message)));
        }
      } catch (_) {
        // Layer tematik bersifat pelengkap - gagal diam-diam saja, jangan
        // ganggu pengalaman peta utama (titik infrastruktur) dengan error.
      } finally {
        if (mounted) setState(() => _boundaryLoading[layer] = false);
      }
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
      }
      _boundaryFeatures.clear();
      _boundaryLoading.clear();
      _filter = null;
      _showFilterBar = true;
      _pickedPoint = null;
      _measuring = false;
      _measureStart = null;
      _measureLines.clear();
    });
    _animatedMoveTo(_initialCenter, _initialZoom);
  }

  bool _boundaryDetailOpen = false;

  void _showBoundaryDetail(List<MapBoundaryFeature> features) {
    if (_boundaryDetailOpen) return;
    _boundaryDetailOpen = true;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => BoundaryDetailSheet(features: features),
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
    final animation = CurvedAnimation(
      parent: controller,
      curve: Curves.easeInOutCubic,
    );

    animation.addListener(() {
      _mapController.move(
        LatLng(latTween.evaluate(animation), lngTween.evaluate(animation)),
        zoomTween.evaluate(animation),
      );
    });
    animation.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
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
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AssetDetailSheet(asset: asset),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repository = context.watch<WaterAssetRepository>();
    final allAssets = repository.allAssets.where((a) => a.hasValidCoordinates);
    final assets = _filter == null
        ? <WaterAsset>[]
        : allAssets.where((a) => a.category == _filter).toList();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.water_drop_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('SIATAB'),
                Text(
                  'Air Tanah & Air Baku',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF7B93A0),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      body: _resolvingInitialView
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _initialCenter,
                    initialZoom: _initialZoom,
                    minZoom: _minZoom,
                    maxZoom: _maxZoom,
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
                      if (bestPerLayer.isNotEmpty) {
                        _showBoundaryDetail(bestPerLayer.values.toList());
                      } else {
                        // No active thematic layer covers this point -
                        // fall back to plain coordinate + elevation lookup.
                        setState(() => _pickedPoint = point);
                        _showCoordinateDetail(point);
                      }
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.siatab.siatab_mobile',
                    ),
                    for (final layer in ThematicLayer.values)
                      if (_activeLayers[layer] == true &&
                          (_boundaryFeatures[layer]?.isNotEmpty ?? false))
                        PolygonLayer<MapBoundaryFeature>(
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
                    MarkerClusterLayerWidget(
                      options: MarkerClusterLayerOptions(
                        maxClusterRadius: 60,
                        size: const Size(42, 42),
                        alignment: Alignment.center,
                        markers: [
                          for (final asset in assets)
                            Marker(
                              point: LatLng(asset.lat, asset.lng),
                              width: 46,
                              height: 52,
                              alignment: Alignment.topCenter,
                              child: GestureDetector(
                                onTap: _measuring
                                    ? () => _addMeasurePoint(
                                        LatLng(asset.lat, asset.lng),
                                      )
                                    : () => _showDetail(asset),
                                child: _MapPin(asset: asset),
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
                        value: _filter,
                        onChanged: (value) => setState(() => _filter = value),
                      ),
                    ),
                  ),
                ),
                if (_measuring)
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeInOutCubic,
                    left: 16,
                    right: 16,
                    top: _showFilterBar ? 92 : 12,
                    child: _MeasureBanner(hasStart: _measureStart != null),
                  ),
                if (_pendingZoomLayer != null)
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeInOutCubic,
                    left: 16,
                    right: 16,
                    top: (_showFilterBar ? 92 : 12) + (_measuring ? 56 : 0),
                    child: _ZoomHintBanner(layer: _pendingZoomLayer!),
                  ),
                if (_filter == null && _showCategoryHint)
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeInOutCubic,
                    left: 16,
                    right: 16,
                    top:
                        (_showFilterBar ? 92 : 12) +
                        (_measuring ? 56 : 0) +
                        (_pendingZoomLayer != null ? 56 : 0),
                    child: const _SelectCategoryHint(),
                  ),
                if (repository.isInitialLoading)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16,
                    child: _LoadingBanner(
                      text: 'Memuat data infrastruktur air...',
                    ),
                  )
                else if (repository.errorMessage != null &&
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
                else if (_filter != null)
                  Positioned(
                    left: 16,
                    bottom: 16,
                    child: _Legend(filter: _filter),
                  ),
                Positioned(
                  right: 16,
                  bottom: 117,
                  child: _LocateMeButton(
                    loading: _locating,
                    onTap: () => _detectLocation(announceError: true),
                  ),
                ),
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: _ZoomControls(
                    onZoomIn: () => _animateZoom(1),
                    onZoomOut: () => _animateZoom(-1),
                  ),
                ),
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeInOutCubic,
                  right: _showMapTools ? 16 : -60,
                  bottom: 229,
                  child: IgnorePointer(
                    ignoring: !_showMapTools,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 180),
                      opacity: _showMapTools ? 1 : 0,
                      child: _MapToolsColumn(
                        onReset: _resetMapView,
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
                Positioned(
                  right: 16,
                  bottom: 173,
                  child: _MapToolsToggle(
                    expanded: _showMapTools,
                    onTap: () => setState(() => _showMapTools = !_showMapTools),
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
    required this.onLayers,
    required this.anyLayerActive,
    required this.showFilterBar,
    required this.onToggleFilterBar,
    required this.measuring,
    required this.onToggleMeasuring,
  });

  final VoidCallback onReset;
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
        const SizedBox(height: 10),
        _MapToolButton(
          icon: Icons.layers_rounded,
          active: anyLayerActive,
          tooltip: 'Layer peta tematik',
          onTap: onLayers,
        ),
        const SizedBox(height: 10),
        _MapToolButton(
          icon: showFilterBar
              ? Icons.filter_alt_rounded
              : Icons.filter_alt_off_rounded,
          active: showFilterBar,
          tooltip: 'Tampilkan/sembunyikan filter',
          onTap: onToggleFilterBar,
        ),
        const SizedBox(height: 10),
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

class _MyLocationDot extends StatelessWidget {
  const _MyLocationDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.18),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          color: AppColors.primary,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 4,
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

class _MapPin extends StatelessWidget {
  const _MapPin({required this.asset});

  final WaterAsset asset;

  @override
  Widget build(BuildContext context) {
    final color = asset.category.color;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2.2),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.4),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(asset.category.icon, color: Colors.white, size: 15),
        ),
      ],
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.value, required this.onChanged});

  final AssetCategory? value;
  final ValueChanged<AssetCategory?> onChanged;

  @override
  Widget build(BuildContext context) {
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
            for (final category in AssetCategory.values)
              _chip(context, category.label, category),
          ],
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, String label, AssetCategory category) {
    final selected = value == category;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: GestureDetector(
        onTap: () => onChanged(selected ? null : category),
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
  const _Legend({this.filter});

  final AssetCategory? filter;

  @override
  Widget build(BuildContext context) {
    final categories = filter == null ? AssetCategory.values : [filter!];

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
          Expanded(
            child: Text(
              'Pilih kategori di atas untuk menampilkan titik di peta',
              style: const TextStyle(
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
  const _ZoomHintBanner({required this.layer});

  final ThematicLayer layer;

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
        mainAxisSize: MainAxisSize.min,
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

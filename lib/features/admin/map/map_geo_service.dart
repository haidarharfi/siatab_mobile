import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../models/water_asset.dart';

/// Matched infrastructure asset inside a nearby radius search.
class NearbyAssetMatch {
  const NearbyAssetMatch({required this.asset, required this.distanceMeters});

  final WaterAsset asset;
  final double distanceMeters;
}

/// Single step in turn-by-turn navigation guidance.
class RouteStep {
  const RouteStep({
    required this.instruction,
    required this.distanceMeters,
    required this.maneuverType,
    required this.location,
  });

  final String instruction;
  final double distanceMeters;
  final String maneuverType;
  final LatLng location;
}

/// Complete driving route result (either live OSRM road route or offline fallback).
class RouteResult {
  const RouteResult({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.steps,
    required this.isSimulated,
  });

  final List<LatLng> points;
  final double distanceMeters;
  final double durationSeconds;
  final List<RouteStep> steps;
  final bool isSimulated;

  int get durationMinutes => math.max(1, (durationSeconds / 60).round());
  double get distanceKm => distanceMeters / 1000;
}

/// Geospatial utilities for nearby radius search, geodesic circle rendering,
/// OSRM / simulated routing, and external Google Maps deep links.
class MapGeoService {
  MapGeoService._();

  static const Distance _distance = Distance();

  static double distanceMetersBetween(LatLng a, LatLng b) =>
      _distance.as(LengthUnit.Meter, a, b);

  static List<NearbyAssetMatch> findNearbyAssetsFromPoint(
    LatLng origin,
    Iterable<WaterAsset> allAssets, {
    required double radiusKm,
    String? excludeAssetId,
  }) {
    final maxMeters = radiusKm * 1000;
    final matches = <NearbyAssetMatch>[];

    for (final asset in allAssets) {
      if (asset.id == excludeAssetId || !asset.hasValidCoordinates) continue;
      final meters = _distance.as(
        LengthUnit.Meter,
        origin,
        LatLng(asset.lat, asset.lng),
      );
      if (meters <= maxMeters) {
        matches.add(NearbyAssetMatch(asset: asset, distanceMeters: meters));
      }
    }

    matches.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    return matches;
  }

  static List<NearbyAssetMatch> findNearbyAssets(
    WaterAsset center,
    Iterable<WaterAsset> allAssets, {
    required double radiusKm,
  }) {
    return findNearbyAssetsFromPoint(
      LatLng(center.lat, center.lng),
      allAssets,
      radiusKm: radiusKm,
      excludeAssetId: center.id,
    );
  }

  static List<LatLng> buildGeodesicCircle(
    LatLng center,
    double radiusMeters, {
    int segments = 72,
  }) {
    final points = <LatLng>[];
    for (var i = 0; i <= segments; i++) {
      final bearing = (i * 360.0 / segments) % 360.0;
      points.add(_distance.offset(center, radiusMeters, bearing));
    }
    return points;
  }

  static Future<RouteResult> fetchRoute(
    LatLng origin,
    WaterAsset destination, {
    http.Client? client,
  }) async {
    final destPoint = LatLng(destination.lat, destination.lng);
    final httpClient = client ?? http.Client();
    final shouldClose = client == null;

    try {
      final uri = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/'
        '${origin.longitude},${origin.latitude};'
        '${destPoint.longitude},${destPoint.latitude}'
        '?overview=full&geometries=geojson&steps=true',
      );

      final response = await httpClient
          .get(uri)
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final routes = json['routes'] as List?;
        if (routes != null && routes.isNotEmpty) {
          final route = routes.first as Map<String, dynamic>;
          final geometry = route['geometry'] as Map<String, dynamic>?;
          final coords = (geometry?['coordinates'] as List?) ?? const [];
          final points = [
            for (final c in coords)
              if (c is List && c.length >= 2)
                LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
          ];

          final distanceMeters = (route['distance'] as num?)?.toDouble() ?? 0;
          final durationSeconds = (route['duration'] as num?)?.toDouble() ?? 0;
          final steps = _parseOsrmSteps(route, destination.name, destPoint);

          if (points.length >= 2 && distanceMeters > 0) {
            return RouteResult(
              points: points,
              distanceMeters: distanceMeters,
              durationSeconds: durationSeconds,
              steps: steps,
              isSimulated: false,
            );
          }
        }
      }
    } catch (_) {
      // Fallback gracefully to simulated polyline route when offline/blocked.
    } finally {
      if (shouldClose) httpClient.close();
    }

    return buildSimulatedRoute(origin, destination);
  }

  static RouteResult buildSimulatedRoute(
    LatLng origin,
    WaterAsset destination,
  ) {
    final destPoint = LatLng(destination.lat, destination.lng);
    final straightMeters = _distance.as(LengthUnit.Meter, origin, destPoint);
    final roadMeters = math.max(120.0, straightMeters * 1.18);
    // Assume ~38 km/h average regional travel speed.
    final durationSeconds = (roadMeters / (38.0 / 3.6)).clamp(60.0, 86400.0);

    // Build a gentle curved polyline with intermediate waypoints.
    const count = 16;
    final dLat = destPoint.latitude - origin.latitude;
    final dLng = destPoint.longitude - origin.longitude;
    final points = <LatLng>[];
    for (var i = 0; i <= count; i++) {
      final t = i / count;
      final curve = math.sin(t * math.pi) * 0.08;
      points.add(
        LatLng(
          origin.latitude + dLat * t - dLng * curve,
          origin.longitude + dLng * t + dLat * curve,
        ),
      );
    }

    final midPoint = points[count ~/ 2];
    final approachPoint = points[(count * 3) ~/ 4];

    final steps = [
      RouteStep(
        instruction: 'Mulai bergerak menuju ${destination.name}',
        distanceMeters: roadMeters * 0.35,
        maneuverType: 'depart',
        location: origin,
      ),
      RouteStep(
        instruction: 'Lanjutkan mengikuti jalur akses infrastruktur air',
        distanceMeters: roadMeters * 0.45,
        maneuverType: 'straight',
        location: midPoint,
      ),
      RouteStep(
        instruction: 'Belok menuju titik lokasi ${destination.name}',
        distanceMeters: roadMeters * 0.20,
        maneuverType: 'turn-right',
        location: approachPoint,
      ),
      RouteStep(
        instruction: 'Tiba di ${destination.name}',
        distanceMeters: 0,
        maneuverType: 'arrive',
        location: destPoint,
      ),
    ];

    return RouteResult(
      points: points,
      distanceMeters: roadMeters,
      durationSeconds: durationSeconds,
      steps: steps,
      isSimulated: true,
    );
  }

  static List<RouteStep> _parseOsrmSteps(
    Map<String, dynamic> route,
    String destinationName,
    LatLng destPoint,
  ) {
    final legs = (route['legs'] as List?) ?? const [];
    final steps = <RouteStep>[];

    for (final leg in legs) {
      if (leg is! Map<String, dynamic>) continue;
      final rawSteps = (leg['steps'] as List?) ?? const [];
      for (final raw in rawSteps) {
        if (raw is! Map<String, dynamic>) continue;
        final maneuver = raw['maneuver'] as Map<String, dynamic>?;
        final type = (maneuver?['type'] as String?) ?? 'straight';
        final modifier = (maneuver?['modifier'] as String?) ?? '';
        final roadName = (raw['name'] as String?)?.trim() ?? '';
        final dist = (raw['distance'] as num?)?.toDouble() ?? 0;
        final locRaw = maneuver?['location'] as List?;
        final loc = (locRaw != null && locRaw.length >= 2)
            ? LatLng(
                (locRaw[1] as num).toDouble(),
                (locRaw[0] as num).toDouble(),
              )
            : destPoint;

        final instruction = _translateManeuver(
          type: type,
          modifier: modifier,
          roadName: roadName,
          destinationName: destinationName,
        );
        final mappedType = _mapManeuverKind(type, modifier);

        steps.add(
          RouteStep(
            instruction: instruction,
            distanceMeters: dist,
            maneuverType: mappedType,
            location: loc,
          ),
        );
      }
    }

    if (steps.isEmpty) {
      steps.add(
        RouteStep(
          instruction: 'Menuju $destinationName',
          distanceMeters: (route['distance'] as num?)?.toDouble() ?? 0,
          maneuverType: 'straight',
          location: destPoint,
        ),
      );
    }
    return steps;
  }

  static String _mapManeuverKind(String type, String modifier) {
    if (type == 'arrive') return 'arrive';
    if (type == 'depart') return 'depart';
    if (modifier.contains('left')) return 'turn-left';
    if (modifier.contains('right')) return 'turn-right';
    return 'straight';
  }

  static String _translateManeuver({
    required String type,
    required String modifier,
    required String roadName,
    required String destinationName,
  }) {
    final street = roadName.isEmpty ? '' : ' ke $roadName';
    if (type == 'arrive') return 'Tiba di $destinationName';
    if (type == 'depart') {
      return roadName.isEmpty
          ? 'Mulai perjalanan menuju tujuan'
          : 'Mulai di $roadName';
    }
    if (type == 'roundabout' || type == 'rotary') {
      return 'Masuk bundaran$street';
    }
    if (modifier.contains('left')) return 'Belok kiri$street';
    if (modifier.contains('right')) return 'Belok kanan$street';
    if (modifier.contains('uturn')) return 'Putar balik$street';
    return roadName.isEmpty ? 'Lurus terus' : 'Lurus terus di $roadName';
  }

  static Future<bool> launchExternalGoogleMaps(
    LatLng destination, {
    LatLng? origin,
  }) async {
    final params = <String, String>{
      'api': '1',
      'destination': '${destination.latitude},${destination.longitude}',
      'travelmode': 'driving',
      if (origin != null) 'origin': '${origin.latitude},${origin.longitude}',
    };
    final webUri = Uri.https('www.google.com', '/maps/dir/', params);
    try {
      if (await launchUrl(webUri, mode: LaunchMode.externalApplication)) {
        return true;
      }
      return await launchUrl(webUri, mode: LaunchMode.platformDefault);
    } catch (_) {
      return false;
    }
  }
}

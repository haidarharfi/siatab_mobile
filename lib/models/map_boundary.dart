import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' hide Path;

enum ThematicLayer { provinsi, wilayahAdmin, cat, ws, hidro, geologi }

extension ThematicLayerInfo on ThematicLayer {
  String get label => switch (this) {
    ThematicLayer.provinsi => 'Batas Provinsi',
    ThematicLayer.wilayahAdmin => 'Batas Wilayah Administrasi',
    ThematicLayer.cat => 'Cekungan Air Tanah (CAT)',
    ThematicLayer.ws => 'Wilayah Sungai (WS)',
    ThematicLayer.hidro => 'Hidrogeologi',
    ThematicLayer.geologi => 'Geologi',
  };

  /// No `mode` query param is sent for `geologi` - the server already
  /// defaults to its lighter, simplified geometry when `mode` is omitted.
  /// `mode=full` can be tens of MB per feature and must never be requested
  /// from the app.
  String get apiPath => switch (this) {
    ThematicLayer.provinsi => '/api/map/prov',
    ThematicLayer.wilayahAdmin => '/api/map/kab',
    ThematicLayer.cat => '/api/map/cat',
    ThematicLayer.ws => '/api/map/ws',
    ThematicLayer.hidro => '/api/map/hidro',
    ThematicLayer.geologi => '/api/map/geologi',
  };

  /// Minimum map zoom before this layer is fetched/shown - keeps bbox (and
  /// therefore feature count/payload size) small. Layers with denser
  /// polygons (`wilayahAdmin`, `hidro`, `geologi`) need a tighter gate -
  /// `geologi` is the densest of all (hundreds of small formation polygons
  /// even for a city-sized area), so it gets the highest floor.
  double get minZoom => switch (this) {
    ThematicLayer.provinsi => 6,
    ThematicLayer.wilayahAdmin => 11,
    ThematicLayer.cat => 7,
    ThematicLayer.ws => 6,
    ThematicLayer.hidro => 10,
    ThematicLayer.geologi => 12,
  };

  Color get fillColor => switch (this) {
    ThematicLayer.provinsi => Colors.transparent,
    ThematicLayer.wilayahAdmin => const Color(
      0xFFEF6C00,
    ).withValues(alpha: 0.08),
    ThematicLayer.cat => const Color(0xFF00897B).withValues(alpha: 0.14),
    ThematicLayer.ws => const Color(0xFF1565C0).withValues(alpha: 0.1),
    ThematicLayer.hidro => const Color(0xFF6D4C41).withValues(alpha: 0.14),
    ThematicLayer.geologi => const Color(0xFFC2185B).withValues(alpha: 0.12),
  };

  Color get borderColor => switch (this) {
    ThematicLayer.provinsi => const Color(0xFF5E35B1),
    ThematicLayer.wilayahAdmin => const Color(0xFFEF6C00),
    ThematicLayer.cat => const Color(0xFF00897B),
    ThematicLayer.ws => const Color(0xFF1565C0),
    ThematicLayer.hidro => const Color(0xFF6D4C41),
    ThematicLayer.geologi => const Color(0xFFC2185B),
  };

  double get borderWidth => switch (this) {
    ThematicLayer.provinsi => 2.4,
    ThematicLayer.ws => 2.2,
    ThematicLayer.wilayahAdmin => 1.2,
    ThematicLayer.cat => 1.6,
    ThematicLayer.hidro => 1,
    ThematicLayer.geologi => 0.8,
  };
}

class MapBoundaryFeature {
  const MapBoundaryFeature({
    required this.layer,
    required this.rings,
    required this.name,
    this.breadcrumb,
    this.details = const [],
  });

  final ThematicLayer layer;
  final List<List<LatLng>> rings;
  final String name;
  final String? breadcrumb;

  /// Curated (label, value) pairs for the detail sheet - only the fields
  /// worth surfacing to a user, in display order. Empty/null source values
  /// are already filtered out.
  final List<(String label, String value)> details;

  /// Bounding-box area proxy (degrees², not geodesic) - used to prefer the
  /// more specific polygon when two features of the same layer overlap at a
  /// tapped point (e.g. a CAT-wide "NON CAT" catch-all polygon underlying a
  /// smaller named CAT zone).
  double get boundingBoxArea {
    double? minLat, maxLat, minLng, maxLng;
    for (final ring in rings) {
      for (final point in ring) {
        minLat = minLat == null
            ? point.latitude
            : math.min(minLat, point.latitude);
        maxLat = maxLat == null
            ? point.latitude
            : math.max(maxLat, point.latitude);
        minLng = minLng == null
            ? point.longitude
            : math.min(minLng, point.longitude);
        maxLng = maxLng == null
            ? point.longitude
            : math.max(maxLng, point.longitude);
      }
    }
    if (minLat == null) return 0;
    return (maxLat! - minLat) * (maxLng! - minLng!);
  }
}

class ParseBoundaryArgs {
  const ParseBoundaryArgs({required this.geojson, required this.layer});

  final Map<String, dynamic> geojson;
  final ThematicLayer layer;
}

/// Top-level so it can run inside a background isolate via `compute()` -
/// boundary GeoJSON can have thousands of coordinate points, decoding and
/// converting it on the main isolate would jank the UI.
List<MapBoundaryFeature> parseBoundaryGeoJson(ParseBoundaryArgs args) {
  final features = (args.geojson['features'] as List?) ?? const [];
  final result = <MapBoundaryFeature>[];

  for (final raw in features) {
    if (raw is! Map) continue;
    final geometry = raw['geometry'];
    if (geometry is! Map) continue;

    final properties = (raw['properties'] as Map?) ?? const {};
    final rings = _extractRings(geometry);
    if (rings.isEmpty) continue;

    final (name, breadcrumb) = _labelFor(args.layer, properties);
    result.add(
      MapBoundaryFeature(
        layer: args.layer,
        rings: rings,
        name: name,
        breadcrumb: breadcrumb,
        details: _detailsFor(args.layer, properties),
      ),
    );
  }

  return result;
}

/// Curated per-layer attribute rows for the detail sheet, in display order.
/// Field names come from the real `/api/map/*` GeoJSON responses - only the
/// ones meaningful to a non-technical user are surfaced here.
List<(String, String)> _detailsFor(ThematicLayer layer, Map properties) {
  String? clean(dynamic value) {
    final text = value?.toString().trim();
    return (text == null || text.isEmpty || text == 'null') ? null : text;
  }

  final rows = <(String, String)>[];
  void add(String label, dynamic value) {
    final text = clean(value);
    if (text != null) rows.add((label, text));
  }

  switch (layer) {
    case ThematicLayer.provinsi:
      add('Provinsi', properties['PROVINSI']);
      add('Kode Provinsi', properties['KODE_PROV']);
    case ThematicLayer.wilayahAdmin:
      add('Desa/Kelurahan', properties['WADMKD']);
      add('Kecamatan', properties['WADMKC']);
      add('Kabupaten/Kota', properties['WADMKK']);
      add('Provinsi', properties['WADMPR']);
      add('Luas Wilayah', properties['LUAS']);
    case ThematicLayer.cat:
      add('Cekungan Air Tanah', properties['CAT']);
      add('Kepulauan', properties['KEPULAUAN']);
      add('Luas', properties['Luas']);
    case ThematicLayer.ws:
      add('Wilayah Sungai', properties['WS']);
      add('Kode WS', properties['KODE_WS']);
      add('Kewenangan', properties['kewenangan']);
      add('Indeks Pengelolaan Air', properties['IPA']);
      add('Status Kualitas Air', properties['Status_Kua']);
    case ThematicLayer.hidro:
      add('Sistem Akuifer', properties['SYS_AQ']);
      add('Produktivitas', properties['PROD']);
      add('Keterusan', properties['KETERUSAN']);
      add('Debit', properties['DEBIT']);
      add('Pulau', properties['Pulau']);
    case ThematicLayer.geologi:
      add('Formasi', properties['FORMASI_LABEL'] ?? properties['NAMA']);
      add('Simbol', properties['SYMBOLS']);
      add('Deskripsi', properties['DESKRIPSI']);
  }

  return rows;
}

(String, String?) _labelFor(ThematicLayer layer, Map properties) {
  String? clean(dynamic value) {
    final text = value?.toString().trim();
    return (text == null || text.isEmpty) ? null : text;
  }

  switch (layer) {
    case ThematicLayer.provinsi:
      return (clean(properties['PROVINSI']) ?? '-', null);
    case ThematicLayer.wilayahAdmin:
      final name = clean(properties['WADMKD']) ?? '-';
      final breadcrumb = [
        properties['WADMKC'],
        properties['WADMKK'],
        properties['WADMPR'],
      ].map(clean).whereType<String>().join(', ');
      return (name, breadcrumb.isEmpty ? null : breadcrumb);
    case ThematicLayer.cat:
      final name = clean(properties['CAT']) ?? '-';
      return (name, clean(properties['KEPULAUAN']));
    case ThematicLayer.ws:
      final name = clean(properties['WS']) ?? '-';
      final ipa = clean(properties['IPA']);
      return (name, ipa != null ? 'Indeks Pengelolaan Air: $ipa' : null);
    case ThematicLayer.hidro:
      final name = clean(properties['SYS_AQ']) ?? 'Hidrogeologi';
      final prod = clean(properties['PROD']);
      return (name, prod != null ? 'Produktivitas akuifer: $prod' : null);
    case ThematicLayer.geologi:
      final name =
          clean(properties['FORMASI_LABEL']) ??
          clean(properties['NAMA']) ??
          '-';
      return (name, clean(properties['DESKRIPSI']));
  }
}

List<List<LatLng>> _extractRings(Map geometry) {
  final type = geometry['type'] as String?;
  final coordinates = geometry['coordinates'];
  final rings = <List<LatLng>>[];

  if (type == 'Polygon' && coordinates is List && coordinates.isNotEmpty) {
    final outer = coordinates.first;
    if (outer is List) rings.add(_toLatLngList(outer));
  } else if (type == 'MultiPolygon' && coordinates is List) {
    for (final polygon in coordinates) {
      if (polygon is List && polygon.isNotEmpty) {
        final outer = polygon.first;
        if (outer is List) rings.add(_toLatLngList(outer));
      }
    }
  }

  return rings;
}

List<LatLng> _toLatLngList(List raw) {
  return raw.whereType<List>().map((point) {
    final lng = (point[0] as num).toDouble();
    final lat = (point[1] as num).toDouble();
    return LatLng(lat, lng);
  }).toList();
}

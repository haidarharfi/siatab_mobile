import 'package:flutter/material.dart';

/// Jenis sensor yang tersedia pada perangkat GeMS.
enum GemsSensorType { aglr, flowMeter, waterQuality }

extension GemsSensorTypeInfo on GemsSensorType {
  String get label => switch (this) {
    GemsSensorType.aglr => 'AGLR',
    GemsSensorType.flowMeter => 'Flow Meter',
    GemsSensorType.waterQuality => 'Water Quality',
  };

  String get shortLabel => switch (this) {
    GemsSensorType.aglr => 'AGLR',
    GemsSensorType.flowMeter => 'FM',
    GemsSensorType.waterQuality => 'WQ',
  };

  IconData get icon => switch (this) {
    GemsSensorType.aglr => Icons.water_rounded,
    GemsSensorType.flowMeter => Icons.speed_rounded,
    GemsSensorType.waterQuality => Icons.science_rounded,
  };

  Color get color => switch (this) {
    GemsSensorType.aglr => const Color(0xFF0E7490),
    GemsSensorType.flowMeter => const Color(0xFF2563EB),
    GemsSensorType.waterQuality => const Color(0xFF7E57C2),
  };

  String get apiSegment => switch (this) {
    GemsSensorType.aglr => 'awlr',
    GemsSensorType.flowMeter => 'flowmeter',
    GemsSensorType.waterQuality => 'water-quality',
  };
}

/// Kondisi koneksi sensor: data terakhir masih segar, sudah lama, atau tidak
/// ada data sama sekali.
enum GemsLiveState { online, stale, offline }

extension GemsLiveStateInfo on GemsLiveState {
  String get label => switch (this) {
    GemsLiveState.online => 'Aktif',
    GemsLiveState.stale => 'Data lama',
    GemsLiveState.offline => 'Tidak ada data',
  };

  Color get color => switch (this) {
    GemsLiveState.online => const Color(0xFF2E9E5B),
    GemsLiveState.stale => const Color(0xFFEF8C1A),
    GemsLiveState.offline => const Color(0xFF7B93A0),
  };

  Color get softColor => switch (this) {
    GemsLiveState.online => const Color(0xFFE1F5E8),
    GemsLiveState.stale => const Color(0xFFFBEEDF),
    GemsLiveState.offline => const Color(0xFFEFF4F7),
  };
}

DateTime? parseGemsDate(Object? value) {
  if (value is DateTime) return value;
  if (value == null) return null;
  final text = value.toString().trim();
  if (text.isEmpty) return null;
  return DateTime.tryParse(text.replaceFirst(' ', 'T'));
}

double? parseGemsDouble(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  final text = value.toString().trim();
  if (text.isEmpty) return null;
  return double.tryParse(text.replaceAll(',', '.'));
}

/// Nilai sentinel seperti -999 dari sensor dianggap tidak tersedia.
bool isValidGemsValue(double? value) =>
    value != null && value.isFinite && value > -900;

String? parseGemsString(Object? value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

/// Ubah pesan teknis dari server menjadi pesan yang bisa dipahami pengguna.
/// Pesan mentah (mis. "Out of memory") tetap dicatat di log oleh pemanggil.
String describeGemsError(Object? error) {
  final text = error?.toString().trim() ?? '';
  final lower = text.toLowerCase();
  if (lower.contains('out of memory') ||
      lower.contains('memory') ||
      lower.contains('memori') ||
      lower.contains('allowed memory size')) {
    return 'Server GeMS sedang kehabisan memori. Coba lagi beberapa saat lagi.';
  }
  if (lower.contains('timeout') || lower.contains('koneksi')) {
    return 'Koneksi ke server GeMS timeout. Periksa jaringan lalu coba lagi.';
  }
  if (lower.contains('terhubung')) {
    return 'Tidak dapat terhubung ke server GeMS. Periksa jaringan lalu coba lagi.';
  }
  if (text.isEmpty) return 'Gagal memuat data GeMS.';
  return text;
}

class GemsWell {
  const GemsWell({
    required this.kodeIntegrasi,
    required this.name,
    this.balai,
    this.latitude,
    this.longitude,
    this.sumurType,
    this.hasAglr = false,
    this.hasFlowMeter = false,
    this.hasWaterQuality = false,
    this.aglrStatus,
    this.aglrLevel,
    this.aglrTimestamp,
    this.flowStatus,
    this.flowRate,
    this.flowUnit,
    this.flowTimestamp,
    this.waterQuality = const {},
    this.waterQualityTimestamp,
  });

  final String kodeIntegrasi;
  final String name;
  final String? balai;
  final double? latitude;
  final double? longitude;
  final String? sumurType;

  final bool hasAglr;
  final bool hasFlowMeter;
  final bool hasWaterQuality;

  final String? aglrStatus;
  final double? aglrLevel;
  final DateTime? aglrTimestamp;

  final String? flowStatus;
  final double? flowRate;
  final String? flowUnit;
  final DateTime? flowTimestamp;

  final Map<String, double?> waterQuality;
  final DateTime? waterQualityTimestamp;

  List<GemsSensorType> get sensors => [
    if (hasAglr) GemsSensorType.aglr,
    if (hasFlowMeter) GemsSensorType.flowMeter,
    if (hasWaterQuality) GemsSensorType.waterQuality,
  ];

  bool get hasValidCoordinates =>
      latitude != null &&
      longitude != null &&
      latitude!.isFinite &&
      longitude!.isFinite &&
      latitude!.abs() <= 90 &&
      longitude!.abs() <= 180 &&
      !(latitude == 0 && longitude == 0);

  DateTime? get latestTimestamp {
    final timestamps = [
      if (hasAglr) aglrTimestamp,
      if (hasFlowMeter) flowTimestamp,
      if (hasWaterQuality) waterQualityTimestamp,
    ].whereType<DateTime>().toList();
    if (timestamps.isEmpty) return null;
    timestamps.sort();
    return timestamps.last;
  }

  GemsLiveState liveStateAt(DateTime reference) {
    final latest = latestTimestamp;
    if (latest == null) return GemsLiveState.offline;
    final age = reference.difference(latest);
    if (age.isNegative || age <= const Duration(hours: 1)) {
      return GemsLiveState.online;
    }
    if (age <= const Duration(days: 1)) return GemsLiveState.stale;
    return GemsLiveState.offline;
  }

  double? get latestLevel =>
      hasAglr && isValidGemsValue(aglrLevel) ? aglrLevel : null;

  double? get latestFlowRate =>
      hasFlowMeter && isValidGemsValue(flowRate) ? flowRate : null;

  Map<String, double?> get validWaterQuality => {
    for (final entry in waterQuality.entries)
      if (isValidGemsValue(entry.value)) entry.key: entry.value,
  };

  String get sensorSummary {
    final parts = <String>[];
    if (hasAglr) {
      parts.add(
        latestLevel == null
            ? 'AGLR'
            : 'AGLR ${latestLevel!.toStringAsFixed(2)} m',
      );
    }
    if (hasFlowMeter) {
      parts.add(
        latestFlowRate == null
            ? 'FM'
            : 'FM ${latestFlowRate!.toStringAsFixed(1)} ${flowUnit ?? 'l/s'}',
      );
    }
    if (hasWaterQuality) {
      final count = validWaterQuality.length;
      parts.add(count == 0 ? 'WQ' : 'WQ $count parameter');
    }
    return parts.isEmpty ? 'Tidak ada sensor aktif' : parts.join(' • ');
  }
}

class GemsSnapshot {
  const GemsSnapshot({
    required this.wells,
    required this.allBalai,
    required this.referenceTime,
    this.computedAt,
  });

  final List<GemsWell> wells;
  final List<String> allBalai;
  final DateTime referenceTime;
  final DateTime? computedAt;

  List<GemsWell> get wellsWithCoordinates =>
      wells.where((well) => well.hasValidCoordinates).toList();

  int get onlineCount => wells
      .where((well) => well.liveStateAt(referenceTime) == GemsLiveState.online)
      .length;

  int get monitoredSensorCount =>
      wells.fold<int>(0, (total, well) => total + well.sensors.length);
}

class GemsDeviceDetail {
  const GemsDeviceDetail({
    required this.id,
    required this.name,
    required this.kodeIntegrasi,
    this.status,
    this.hasAglr = false,
    this.hasFlowMeter = false,
    this.hasWaterQuality = false,
    this.latitude,
    this.longitude,
    this.balai,
    this.province,
    this.city,
    this.district,
    this.village,
    this.vendorName,
    this.awlrLastSeenAt,
    this.flowMeterLastSeenAt,
    this.waterQualityLastSeenAt,
    this.awlrStatus,
    this.flowMeterStatus,
    this.waterQualityStatus,
    this.featureIds = const {},
  });

  final int id;
  final String name;
  final String kodeIntegrasi;
  final String? status;
  final bool hasAglr;
  final bool hasFlowMeter;
  final bool hasWaterQuality;
  final double? latitude;
  final double? longitude;
  final String? balai;
  final String? province;
  final String? city;
  final String? district;
  final String? village;
  final String? vendorName;
  final String? awlrLastSeenAt;
  final String? flowMeterLastSeenAt;
  final String? waterQualityLastSeenAt;
  final String? awlrStatus;
  final String? flowMeterStatus;
  final String? waterQualityStatus;
  final Map<GemsSensorType, int> featureIds;

  int featureIdFor(GemsSensorType type) => featureIds[type] ?? id;

  List<GemsSensorType> get sensors => [
    if (hasAglr) GemsSensorType.aglr,
    if (hasFlowMeter) GemsSensorType.flowMeter,
    if (hasWaterQuality) GemsSensorType.waterQuality,
  ];

  String get locationLabel => [
    village,
    district,
    city,
    province,
  ].whereType<String>().where((value) => value.trim().isNotEmpty).join(', ');

  String? sensorLastSeen(GemsSensorType type) => switch (type) {
    GemsSensorType.aglr => awlrLastSeenAt,
    GemsSensorType.flowMeter => flowMeterLastSeenAt,
    GemsSensorType.waterQuality => waterQualityLastSeenAt,
  };

  String? sensorStatus(GemsSensorType type) => switch (type) {
    GemsSensorType.aglr => awlrStatus,
    GemsSensorType.flowMeter => flowMeterStatus,
    GemsSensorType.waterQuality => waterQualityStatus,
  };
}

class GemsReadingPoint {
  const GemsReadingPoint({this.timestamp, this.value, this.metrics = const {}});

  final DateTime? timestamp;
  final double? value;
  final Map<String, double?> metrics;

  static const waterQualityFields = <String, String>{
    'ph': 'pH',
    'tds': 'TDS',
    'turbidity': 'Turbidity',
    'ammonia_nitrogen': 'Ammonia',
    'salinity': 'Salinity',
    'temperature': 'Temperature',
    'dissolved_oxygen': 'DO',
  };

  static const waterQualityUnits = <String, String>{
    'ph': '',
    'tds': 'mg/L',
    'turbidity': 'NTU',
    'ammonia_nitrogen': 'mg/L',
    'salinity': 'ppt',
    'temperature': '°C',
    'dissolved_oxygen': 'mg/L',
  };

  GemsReadingPoint? validFor(GemsSensorType type) {
    if (type == GemsSensorType.waterQuality) {
      return metrics.values.any(isValidGemsValue) ? this : null;
    }
    return isValidGemsValue(value) ? this : null;
  }
}

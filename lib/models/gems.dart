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

/// Alat dianggap "tidak update" bila bacaan terakhirnya lebih lama dari ini.
const gemsNotUpdatingAfter = Duration(days: 1);

bool gemsNotUpdating(DateTime? lastReading, DateTime reference) {
  if (lastReading == null) return true;
  return reference.difference(lastReading) > gemsNotUpdatingAfter;
}

/// "5 jam", "3 hari", "4 bulan", "2 tahun" — lama alat tidak mengirim data.
String gemsAgeLabel(Duration age) {
  final days = age.inDays;
  if (days < 1) return '${age.inHours} jam';
  if (days < 30) return '$days hari';
  if (days < 365) return '${days ~/ 30} bulan';
  return '${days ~/ 365} tahun';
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
    this.statusConfig,
  });

  /// Ambang batas AMAN/RAWAN/KRITIS/RUSAK AGLR (null bila belum diisi).
  final GemsStatusConfig? statusConfig;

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

/// Status muka air tanah AGLR, sama dengan website SIATAB.
enum GemsLevelStatus { aman, rawan, kritis, rusak }

extension GemsLevelStatusInfo on GemsLevelStatus {
  /// Kunci di `status_config` dari server.
  String get key => switch (this) {
    GemsLevelStatus.aman => 'AMAN',
    GemsLevelStatus.rawan => 'RAWAN',
    GemsLevelStatus.kritis => 'KRITIS',
    GemsLevelStatus.rusak => 'RUSAK',
  };

  String get label => key;

  /// Warna sama dengan website (ViewAGLR.vue).
  Color get color => switch (this) {
    GemsLevelStatus.aman => const Color(0xFF22C55E),
    GemsLevelStatus.rawan => const Color(0xFF3B82F6),
    GemsLevelStatus.kritis => const Color(0xFFF59E0B),
    GemsLevelStatus.rusak => const Color(0xFFEF4444),
  };

  Color get softColor => color.withValues(alpha: 0.12);
}

/// Satu batas status (min–max, dalam meter). Null = tanpa batas.
class GemsStatusRange {
  const GemsStatusRange({this.min, this.max});

  final double? min;
  final double? max;
}

/// Ambang batas AMAN/RAWAN/KRITIS/RUSAK per alat (`status_config`).
class GemsStatusConfig {
  const GemsStatusConfig(this.ranges);

  final Map<GemsLevelStatus, GemsStatusRange> ranges;

  bool get isEmpty => ranges.isEmpty;

  static GemsStatusConfig? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final ranges = <GemsLevelStatus, GemsStatusRange>{};
    for (final status in GemsLevelStatus.values) {
      final rule = raw[status.key];
      if (rule is! Map) continue;
      ranges[status] = GemsStatusRange(
        min: parseGemsDouble(rule['min']),
        max: parseGemsDouble(rule['max']),
      );
    }
    return ranges.isEmpty ? null : GemsStatusConfig(ranges);
  }

  /// Bentuk JSON sama dengan `status_config` dari server (untuk cache).
  Map<String, dynamic> toJson() => {
    for (final entry in ranges.entries)
      entry.key.key: {'min': entry.value.min, 'max': entry.value.max},
  };

  /// Aturan sama persis dengan website & backend
  /// (`resolveWaterLevelStatus`): dicek RUSAK → KRITIS → RAWAN → AMAN;
  /// melewati batas atas RUSAK tetap RUSAK; selain itu AMAN.
  GemsLevelStatus resolve(double level) {
    const order = [
      GemsLevelStatus.rusak,
      GemsLevelStatus.kritis,
      GemsLevelStatus.rawan,
      GemsLevelStatus.aman,
    ];
    for (final status in order) {
      final rule = ranges[status];
      if (rule == null) continue;
      final minOk = rule.min == null || level >= rule.min!;
      final maxOk = rule.max == null || level <= rule.max!;
      if (minOk && maxOk) return status;
    }
    final rusakMax = ranges[GemsLevelStatus.rusak]?.max;
    if (rusakMax != null && level > rusakMax) return GemsLevelStatus.rusak;
    return GemsLevelStatus.aman;
  }
}

/// Satu titik harian jam 00.00 (seperti grafik "Per Jam 00.00" di website).
class GemsDailyReading {
  const GemsDailyReading({
    required this.day,
    required this.value,
    required this.sourceTime,
  });

  /// Tanggal, jam 00:00.
  final DateTime day;
  final double value;

  /// Waktu bacaan asli yang dipakai (bisa 23:55 hari sebelumnya, 00:05, dst).
  final DateTime sourceTime;

  GemsReadingPoint toPoint() => GemsReadingPoint(timestamp: day, value: value);
}

/// Ambil satu nilai per hari untuk jam 00.00, dengan aturan yang sama
/// dengan website (ViewAGLR.vue `normalizeMiniReadings`):
/// 1. bacaan tepat 00:00;
/// 2. kalau tidak ada, bacaan terakhir sebelum 00:00 (maks. 24 jam);
/// 3. kalau tidak ada, bacaan pertama setelah 00:00 di hari yang sama.
/// Hasil diurutkan dari yang terlama.
List<GemsDailyReading> dailyMidnightReadings(List<GemsReadingPoint> readings) {
  final rows = [
    for (final r in readings)
      if (r.timestamp != null && isValidGemsValue(r.value)) r,
  ]..sort((a, b) => a.timestamp!.compareTo(b.timestamp!));
  if (rows.isEmpty) return const [];

  DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);
  final days = <DateTime>{for (final r in rows) dayOf(r.timestamp!)}.toList()
    ..sort();

  final result = <GemsDailyReading>[];
  var cursor = 0; // indeks bacaan pertama yang >= target hari ini
  for (final day in days) {
    while (cursor < rows.length && rows[cursor].timestamp!.isBefore(day)) {
      cursor++;
    }
    GemsReadingPoint? selected;
    if (cursor < rows.length && rows[cursor].timestamp == day) {
      selected = rows[cursor];
    } else if (cursor > 0 &&
        day.difference(rows[cursor - 1].timestamp!) <=
            const Duration(hours: 24)) {
      selected = rows[cursor - 1];
    } else if (cursor < rows.length && dayOf(rows[cursor].timestamp!) == day) {
      selected = rows[cursor];
    }
    if (selected == null) continue;
    result.add(
      GemsDailyReading(
        day: day,
        value: selected.value!,
        sourceTime: selected.timestamp!,
      ),
    );
  }
  return result;
}

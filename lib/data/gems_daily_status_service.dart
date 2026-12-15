import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/gems.dart';
import 'gems_api_client.dart';

/// Hasil pemeriksaan status AGLR harian (nilai jam 00.00 terakhir) satu alat.
class GemsDailyStatus {
  const GemsDailyStatus({
    required this.well,
    this.config,
    this.lastDaily,
    this.error,
  });

  final GemsWell well;

  /// Ambang batas AMAN/RAWAN/KRITIS/RUSAK; null bila belum diisi di server.
  final GemsStatusConfig? config;

  /// Nilai jam 00.00 terakhir (aturan sama dengan website).
  final GemsDailyReading? lastDaily;

  /// Pesan bila alat ini gagal diperiksa.
  final String? error;

  GemsLevelStatus? get status {
    final daily = lastDaily;
    final cfg = config;
    if (daily == null || cfg == null) return null;
    return cfg.resolve(daily.value);
  }

  /// Urutan tampil: paling parah dulu, lalu yang belum punya status.
  int get severityRank => switch (status) {
    GemsLevelStatus.rusak => 0,
    GemsLevelStatus.kritis => 1,
    GemsLevelStatus.rawan => 2,
    GemsLevelStatus.aman => 3,
    null => error != null ? 5 : 4,
  };
}

/// Cache per alat: nilai jam 00.00 terakhir + kapan diperiksa.
class _CachedDaily {
  const _CachedDaily({
    required this.checkedDay,
    required this.lastReading,
    this.day,
    this.value,
    this.sourceTime,
  });

  final String checkedDay;
  final String? lastReading;
  final DateTime? day;
  final double? value;
  final DateTime? sourceTime;

  GemsDailyReading? get reading => day == null || value == null
      ? null
      : GemsDailyReading(day: day!, value: value!, sourceTime: sourceTime!);

  Map<String, dynamic> toJson() => {
    'checked': checkedDay,
    'last': lastReading,
    'day': day?.toIso8601String(),
    'value': value,
    'source': sourceTime?.toIso8601String(),
  };

  static _CachedDaily? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final checked = raw['checked'];
    if (checked is! String) return null;
    final day = DateTime.tryParse(raw['day']?.toString() ?? '');
    final source = DateTime.tryParse(raw['source']?.toString() ?? '');
    final value = raw['value'];
    return _CachedDaily(
      checkedDay: checked,
      lastReading: raw['last'] as String?,
      day: day,
      value: value is num ? value.toDouble() : null,
      sourceTime: source ?? day,
    );
  }
}

/// Menghitung status AGLR harian untuk semua alat GeMS.
///
/// Server landing GeMS menghitung status dari bacaan *terbaru*, sedangkan
/// website memakai nilai jam 00.00 terakhir. Supaya sama dengan website,
/// tiap alat diperiksa di sini:
/// 1. ambang batas semua alat diambil sekaligus (`GET /api/device`);
/// 2. bacaan tiap alat diambil (3 hari terakhir, atau 5.000 bacaan terakhir
///    untuk alat yang sudah lama tidak mengirim data), lalu dipilih nilai
///    jam 00.00 terakhir.
///
/// Endpoint publik dibatasi 120 permintaan/menit per IP, jadi permintaan
/// diberi jeda dan hasilnya disimpan di HP: alat aktif cukup diperiksa
/// sekali sehari, alat yang tidak mengirim data baru tidak diperiksa ulang.
///
/// Hanya membaca (GET) — tidak ada data yang dikirim ke server.
class GemsDailyStatusService extends ChangeNotifier {
  GemsDailyStatusService(this._client);

  final GemsApiClient _client;

  static const _prefsKey = 'gems_daily_status_v2';

  /// Permintaan paralel & jeda minimum antar permintaan (±90/menit), agar
  /// tetap di bawah batas server dan menyisakan kuota untuk peta.
  static const _concurrency = 3;
  static const _minGap = Duration(milliseconds: 660);
  static const _maxAttempts = 4;

  /// Alat yang data terakhirnya lebih baru dari ini cukup diambil 3 hari.
  static const _recentWindow = Duration(days: 2);

  final Map<String, GemsDailyStatus> _results = {};
  Map<String, _CachedDaily> _cache = {};
  Map<String, GemsStatusConfig?> _configs = {};
  Map<String, int> _featureIds = {};
  String? _configsDay;
  bool _cacheLoaded = false;

  GemsSnapshot? _snapshot;
  DateTime? _checkedAt;
  int _total = 0;
  int _done = 0;
  bool _running = false;
  String? _error;
  Future<void>? _inFlight;
  DateTime _nextSlot = DateTime.fromMillisecondsSinceEpoch(0);

  UnmodifiableListView<GemsDailyStatus> get results =>
      UnmodifiableListView(_results.values);
  GemsSnapshot? get snapshot => _snapshot;
  DateTime? get checkedAt => _checkedAt;

  /// Jumlah alat yang perlu diambil dari server pada pemeriksaan ini.
  int get total => _total;
  int get done => _done;
  bool get running => _running;
  String? get error => _error;
  bool get hasResults => _results.isNotEmpty;
  int get failedCount => _results.values.where((r) => r.error != null).length;

  GemsDailyStatus? resultFor(String kodeIntegrasi) => _results[kodeIntegrasi];

  /// Jalankan pemeriksaan. Alat yang hasilnya masih berlaku (sudah diperiksa
  /// hari ini, atau tidak ada data baru) diambil dari cache. [force]
  /// memeriksa ulang semua alat yang datanya berubah. [priority] diperiksa
  /// lebih dulu (mis. alat yang dipantau).
  Future<void> refresh({bool force = false, Set<String> priority = const {}}) {
    final existing = _inFlight;
    if (existing != null) return existing;
    final future = _run(
      force: force,
      priority: priority,
    ).whenComplete(() => _inFlight = null);
    _inFlight = future;
    return future;
  }

  static String _dayKey(DateTime time) =>
      '${time.year.toString().padLeft(4, '0')}-'
      '${time.month.toString().padLeft(2, '0')}-'
      '${time.day.toString().padLeft(2, '0')}';

  Future<void> _run({
    required bool force,
    required Set<String> priority,
  }) async {
    _running = true;
    _error = null;
    _done = 0;
    _total = 0;
    notifyListeners();

    try {
      await _loadCache();
      final snapshot = await _client.fetchSnapshot(force: force);
      _snapshot = snapshot;
      final wells = snapshot.wells.where((well) => well.hasAglr).toList();
      final today = _dayKey(DateTime.now());

      final missingConfig = wells.any(
        (well) => !_featureIds.containsKey(well.kodeIntegrasi),
      );
      if (force || _configsDay != today || missingConfig) {
        final devices = await _withRetry(_client.fetchAllDevices);
        _configs = {
          for (final entry in devices.entries)
            entry.key: entry.value.statusConfig,
        };
        _featureIds = {
          for (final entry in devices.entries)
            entry.key: entry.value.featureIdFor(GemsSensorType.aglr),
        };
        _configsDay = today;
        await _saveCache();
      }

      // Pakai cache untuk alat yang hasilnya masih berlaku.
      final queue = <GemsWell>[];
      final fresh = <String, GemsDailyStatus>{};
      for (final well in wells) {
        final kode = well.kodeIntegrasi;
        final cached = _cache[kode];
        final lastReading = well.aglrTimestamp?.toIso8601String();
        final unchanged = cached != null && cached.lastReading == lastReading;
        final checkedToday = cached != null && cached.checkedDay == today;
        if (cached != null && (unchanged || (!force && checkedToday))) {
          fresh[kode] = GemsDailyStatus(
            well: well,
            config: _configs[kode],
            lastDaily: cached.reading,
          );
        } else {
          queue.add(well);
        }
      }
      // Alat yang menunggu giliran tetap tampil dengan hasil sebelumnya.
      final previous = Map.of(_results);
      _results
        ..clear()
        ..addAll(fresh);
      for (final well in queue) {
        final before = previous[well.kodeIntegrasi];
        if (before != null) _results[well.kodeIntegrasi] = before;
      }
      queue.sort((a, b) {
        final pa = priority.contains(a.kodeIntegrasi) ? 0 : 1;
        final pb = priority.contains(b.kodeIntegrasi) ? 0 : 1;
        if (pa != pb) return pa - pb;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      _total = queue.length;
      notifyListeners();

      final pending = Queue<GemsWell>.of(queue);
      Future<void> worker() async {
        while (pending.isNotEmpty) {
          final well = pending.removeFirst();
          final result = await _check(well, snapshot.referenceTime, today);
          _results[well.kodeIntegrasi] = result;
          _done++;
          notifyListeners();
        }
      }

      await Future.wait([
        for (var i = 0; i < math.min(_concurrency, queue.length); i++) worker(),
      ]);
      await _saveCache();
      _checkedAt = DateTime.now();
    } on GemsApiException catch (error) {
      debugPrint('Gagal memeriksa status AGLR: ${error.message}');
      _error = describeGemsError(error);
    } catch (error) {
      debugPrint('Gagal memeriksa status AGLR: $error');
      _error = describeGemsError(error);
    } finally {
      _running = false;
      notifyListeners();
    }
  }

  /// Tunggu giliran agar laju permintaan tetap di bawah batas server.
  Future<void> _throttle() async {
    final now = DateTime.now();
    final slot = _nextSlot.isAfter(now) ? _nextSlot : now;
    _nextSlot = slot.add(_minGap);
    final wait = slot.difference(now);
    if (wait > Duration.zero) await Future<void>.delayed(wait);
  }

  /// Jalankan permintaan dengan jeda; bila server membalas 429, tunggu lalu
  /// coba lagi.
  Future<T> _withRetry<T>(Future<T> Function() request) async {
    for (var attempt = 1; ; attempt++) {
      await _throttle();
      try {
        return await request();
      } on GemsApiException catch (error) {
        if (!error.isRateLimited || attempt >= _maxAttempts) rethrow;
        final pause = error.retryAfter ?? const Duration(seconds: 20);
        debugPrint('GeMS 429, jeda ${pause.inSeconds} detik');
        final resume = DateTime.now().add(pause);
        if (resume.isAfter(_nextSlot)) _nextSlot = resume;
      }
    }
  }

  Future<GemsDailyStatus> _check(
    GemsWell well,
    DateTime reference,
    String today,
  ) async {
    final kode = well.kodeIntegrasi;
    final config = _configs[kode];
    final featureId = _featureIds[kode];
    if (featureId == null) {
      return GemsDailyStatus(
        well: well,
        config: config,
        error: 'Alat tidak ditemukan di server.',
      );
    }
    try {
      final last = well.aglrTimestamp;
      final recent =
          last != null && reference.difference(last) <= _recentWindow;

      var readings = await _withRetry(
        () => _client.fetchReadings(
          featureId,
          GemsSensorType.aglr,
          range: recent ? '3d' : 'all',
        ),
      );
      if (recent && readings.isEmpty) {
        // Jam server/alat berbeda: ambil 5.000 bacaan terakhir saja.
        readings = await _withRetry(
          () => _client.fetchReadings(
            featureId,
            GemsSensorType.aglr,
            range: 'all',
          ),
        );
      }
      final daily = dailyMidnightReadings(readings);
      final lastDaily = daily.isEmpty ? null : daily.last;
      _cache[kode] = _CachedDaily(
        checkedDay: today,
        lastReading: last?.toIso8601String(),
        day: lastDaily?.day,
        value: lastDaily?.value,
        sourceTime: lastDaily?.sourceTime,
      );
      return GemsDailyStatus(well: well, config: config, lastDaily: lastDaily);
    } on GemsApiException catch (error) {
      final previous = _cache[kode]?.reading;
      return GemsDailyStatus(
        well: well,
        config: config,
        lastDaily: previous,
        error: describeGemsError(error),
      );
    } catch (error) {
      return GemsDailyStatus(
        well: well,
        config: config,
        error: describeGemsError(error),
      );
    }
  }

  Future<void> _loadCache() async {
    if (_cacheLoaded) return;
    _cacheLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final devices = decoded['devices'];
      if (devices is Map) {
        _cache = {
          for (final entry in devices.entries)
            entry.key.toString(): ?_CachedDaily.fromJson(entry.value),
        };
      }
      final configs = decoded['configs'];
      if (configs is Map) {
        _configs = {
          for (final entry in configs.entries)
            entry.key.toString(): GemsStatusConfig.fromJson(entry.value),
        };
      }
      final featureIds = decoded['featureIds'];
      if (featureIds is Map) {
        _featureIds = {
          for (final entry in featureIds.entries)
            if (entry.value is num)
              entry.key.toString(): (entry.value as num).toInt(),
        };
      }
      _configsDay = decoded['configsDay'] as String?;
    } catch (error) {
      debugPrint('Gagal membaca cache status AGLR: $error');
    }
  }

  Future<void> _saveCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode({
          'configsDay': _configsDay,
          'configs': {
            for (final entry in _configs.entries)
              if (_featureIds.containsKey(entry.key) ||
                  _cache.containsKey(entry.key))
                entry.key: entry.value?.toJson(),
          },
          'featureIds': _featureIds,
          'devices': {
            for (final entry in _cache.entries) entry.key: entry.value.toJson(),
          },
        }),
      );
    } catch (error) {
      debugPrint('Gagal menyimpan cache status AGLR: $error');
    }
  }
}

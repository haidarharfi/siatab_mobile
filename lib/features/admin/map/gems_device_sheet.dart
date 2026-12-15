import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_lottie_loading.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/gems_api_client.dart';
import '../../../data/gems_favorites_store.dart';
import '../../../models/gems.dart';
import 'gems_trend_fullscreen.dart';

class GemsDeviceSheet extends StatefulWidget {
  const GemsDeviceSheet({
    super.key,
    required this.well,
    required this.client,
    required this.referenceTime,
  });

  final GemsWell well;
  final GemsApiClient client;
  final DateTime referenceTime;

  @override
  State<GemsDeviceSheet> createState() => _GemsDeviceSheetState();
}

class _GemsDeviceSheetState extends State<GemsDeviceSheet> {
  static final _dateFormat = DateFormat('dd MMM yyyy HH:mm');

  GemsDeviceDetail? _detail;
  GemsSensorType? _selectedType;
  final Map<GemsSensorType, String> _ranges = {};
  final Map<GemsSensorType, List<GemsReadingPoint>> _readings = {};

  /// Semua bacaan mentah AGLR (range "all", sama dengan grafik 00.00 di
  /// website). Dipakai untuk data harian jam 00.00 & status AMAN/RAWAN/...
  List<GemsReadingPoint>? _aglrAll;
  List<GemsDailyReading> _aglrDaily = const [];

  /// Rentang khusus: satu titik per hari jam 00.00 (AGLR).
  static const dailyRange = 'daily';
  bool _loading = true;
  bool _inFlight = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.well.sensors.isEmpty
        ? null
        : widget.well.sensors.first;
    _load();
  }

  String _rangeFor(GemsSensorType type) =>
      _ranges[type] ?? (type == GemsSensorType.waterQuality ? 'all' : '1d');

  List<GemsSensorType> get _availableSensors {
    if (widget.well.sensors.isNotEmpty) return widget.well.sensors;
    return _detail?.sensors ?? const [];
  }

  Future<void> _load() async {
    if (_inFlight) return;
    _inFlight = true;
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final detail =
          _detail ??
          await widget.client.fetchDeviceDetail(widget.well.kodeIntegrasi);
      if (detail == null) {
        throw GemsApiException('Detail perangkat tidak ditemukan.');
      }

      final sensors = widget.well.sensors.isNotEmpty
          ? widget.well.sensors
          : detail.sensors;
      final results = await Future.wait(
        sensors.map((type) async {
          final range = _rangeFor(type);
          final fetchRange = range == dailyRange ? 'all' : range;
          final readings = await widget.client.fetchReadings(
            detail.featureIdFor(type),
            type,
            range: fetchRange,
          );
          return MapEntry(type, readings);
        }),
      );

      // Data harian 00.00 butuh seluruh bacaan mentah (sama dengan website).
      var aglrAll = _aglrAll;
      if (sensors.contains(GemsSensorType.aglr)) {
        final fetchedAll =
            _rangeFor(GemsSensorType.aglr) == 'all' ||
            _rangeFor(GemsSensorType.aglr) == dailyRange;
        if (fetchedAll) {
          aglrAll = results
              .firstWhere((e) => e.key == GemsSensorType.aglr)
              .value;
        } else {
          aglrAll ??= await widget.client.fetchReadings(
            detail.featureIdFor(GemsSensorType.aglr),
            GemsSensorType.aglr,
            range: 'all',
          );
        }
      }

      if (!mounted) return;
      setState(() {
        _detail = detail;
        _readings
          ..clear()
          ..addEntries(results);
        if (aglrAll != null && !identical(aglrAll, _aglrAll)) {
          _aglrAll = aglrAll;
          _aglrDaily = dailyMidnightReadings(aglrAll);
        }
        if (_selectedType == null || !sensors.contains(_selectedType)) {
          _selectedType = sensors.isEmpty ? null : sensors.first;
        }
      });
    } on GemsApiException catch (error) {
      debugPrint('Gagal memuat detail GeMS: ${error.message}');
      if (mounted) setState(() => _error = describeGemsError(error));
    } catch (error) {
      debugPrint('Gagal memuat detail GeMS: $error');
      if (mounted) {
        setState(() => _error = describeGemsError(error));
      }
    } finally {
      _inFlight = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sensors = _availableSensors;
    final selected = _selectedType != null && sensors.contains(_selectedType)
        ? _selectedType
        : (sensors.isEmpty ? null : sensors.first);
    final liveState = widget.well.liveStateAt(widget.referenceTime);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: liveState.softColor,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.sensors_rounded,
                      color: liveState.color,
                      size: 27,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.well.kodeIntegrasi,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF7B93A0),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.well.name,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if ((_detail?.balai ?? widget.well.balai) != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            _detail?.balai ?? widget.well.balai!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF4C6470),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  _FavoriteButton(kodeIntegrasi: widget.well.kodeIntegrasi),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'Tutup',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  StatusPill(
                    text: liveState.label,
                    color: liveState.color,
                    softColor: liveState.softColor,
                  ),
                  if (_detail?.status != null)
                    StatusPill(
                      text: _detail!.status!,
                      color: AppColors.primary,
                      softColor: AppColors.airBakuSoft,
                    ),
                  for (final type in sensors)
                    StatusPill(
                      text: type.label,
                      color: type.color,
                      softColor: type.color.withValues(alpha: 0.1),
                    ),
                ],
              ),
              if (gemsNotUpdating(
                widget.well.latestTimestamp,
                widget.referenceTime,
              )) ...[
                const SizedBox(height: 12),
                _NotUpdatingBanner(
                  lastReading: widget.well.latestTimestamp,
                  referenceTime: widget.referenceTime,
                  formatDate: _formatDate,
                ),
              ],
              const SizedBox(height: 16),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: AppLottieLoading(size: 90),
                )
              else if (_error != null)
                _ErrorCard(message: _error!, onRetry: _load)
              else if (selected == null)
                const _EmptyCard(
                  message: 'Perangkat ini belum memiliki sensor aktif.',
                )
              else ...[
                _SensorTabs(
                  sensors: sensors,
                  selected: selected,
                  onSelected: (type) => setState(() => _selectedType = type),
                ),
                const SizedBox(height: 14),
                _sensorPanel(selected),
              ],
              if (_detail != null) ...[
                const SizedBox(height: 18),
                _DetailInfo(detail: _detail!, formatDate: _formatDate),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _sensorPanel(GemsSensorType type) {
    final isAglr = type == GemsSensorType.aglr;
    final daily = isAglr && _rangeFor(type) == dailyRange;
    final readings = daily
        ? [for (final d in _aglrDaily.reversed) d.toPoint()]
        : _readings[type] ?? const <GemsReadingPoint>[];

    // Status AGLR = nilai jam 00.00 terakhir vs ambang batas alat,
    // sama dengan website. Tanpa ambang batas: pakai status dari server.
    final config = isAglr ? _detail?.statusConfig : null;
    final lastDaily = _aglrDaily.isEmpty ? null : _aglrDaily.last;
    final levelStatus = config != null && lastDaily != null
        ? config.resolve(lastDaily.value)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _RangeChips(
          options: [
            ..._RangeChips.baseOptions,
            if (isAglr) (dailyRange, 'Harian 00.00'),
          ],
          selected: _rangeFor(type),
          onChanged: (range) {
            setState(() => _ranges[type] = range);
            _load();
          },
        ),
        const SizedBox(height: 12),
        if (readings.isEmpty)
          _EmptyCard(
            message: type == GemsSensorType.waterQuality
                ? 'Belum ada data water quality pada rentang ini.'
                : 'Belum ada data ${type.label} pada rentang ini.',
          )
        else if (type == GemsSensorType.waterQuality)
          _WaterQualityPanel(
            latest: readings.first,
            readings: readings,
            formatDate: _formatDate,
          )
        else
          _SensorReadingPanel(
            type: type,
            latest: readings.first,
            readings: readings,
            status: type == GemsSensorType.aglr
                ? widget.well.aglrStatus
                : widget.well.flowStatus,
            levelStatus: levelStatus,
            statusDaily: levelStatus == null ? null : lastDaily,
            statusConfig: config,
            daily: daily,
            unit: type == GemsSensorType.aglr
                ? 'm'
                : (widget.well.flowUnit ?? 'l/s'),
            formatDate: _formatDate,
            deviceName: widget.well.name,
          ),
      ],
    );
  }

  String _formatDate(DateTime? value) =>
      value == null ? '-' : _dateFormat.format(value);
}

class _SensorTabs extends StatelessWidget {
  const _SensorTabs({
    required this.sensors,
    required this.selected,
    required this.onSelected,
  });

  final List<GemsSensorType> sensors;
  final GemsSensorType selected;
  final ValueChanged<GemsSensorType> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (final type in sensors)
            Expanded(
              child: GestureDetector(
                onTap: () => onSelected(type),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: type == selected ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: type == selected
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        type.icon,
                        size: 15,
                        color: type == selected
                            ? type.color
                            : const Color(0xFF7B93A0),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          type.shortLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: type == selected
                                ? type.color
                                : const Color(0xFF7B93A0),
                          ),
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

class _RangeChips extends StatelessWidget {
  const _RangeChips({
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<(String, String)> options;
  final String selected;
  final ValueChanged<String> onChanged;

  /// Kode rentang harus sama dengan yang dikenal server
  /// (1h/3h/6h/1d/3d/1w/1m/3m/6m/1y/all); kode lain dianggap "semua".
  static const baseOptions = <(String, String)>[
    ('1d', '24 jam'),
    ('1w', '7 hari'),
    ('1m', '30 hari'),
    ('all', 'Semua'),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final option in options)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: GestureDetector(
                onTap: () => onChanged(option.$1),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: option.$1 == selected
                        ? AppColors.primary
                        : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: option.$1 == selected
                          ? AppColors.primary
                          : const Color(0xFFE4EBEF),
                    ),
                  ),
                  child: Text(
                    option.$2,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: option.$1 == selected
                          ? Colors.white
                          : const Color(0xFF4C6470),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SensorReadingPanel extends StatelessWidget {
  const _SensorReadingPanel({
    required this.type,
    required this.latest,
    required this.readings,
    required this.status,
    required this.unit,
    required this.formatDate,
    required this.deviceName,
    this.levelStatus,
    this.statusDaily,
    this.statusConfig,
    this.daily = false,
  });

  final GemsSensorType type;
  final GemsReadingPoint latest;
  final List<GemsReadingPoint> readings;
  final String? status;

  /// Status AMAN/RAWAN/KRITIS/RUSAK dari nilai 00.00 terakhir (AGLR).
  final GemsLevelStatus? levelStatus;
  final GemsDailyReading? statusDaily;
  final GemsStatusConfig? statusConfig;

  /// true = [readings] berisi titik harian jam 00.00.
  final bool daily;

  static final _dayFormat = DateFormat("dd MMM yyyy '00.00'");

  String _rowDate(DateTime? time) =>
      daily && time != null ? _dayFormat.format(time) : formatDate(time);
  final String unit;
  final String Function(DateTime?) formatDate;
  final String deviceName;

  void _openFullscreen(BuildContext context, List<GemsReadingPoint> points) {
    GemsTrendFullscreenPage.open(
      context,
      title: daily ? 'Tren ${type.label} Harian (00.00)' : 'Tren ${type.label}',
      subtitle: deviceName,
      readings: points,
      color: type.color,
      unit: unit,
      decimals: type == GemsSensorType.aglr ? 2 : 1,
      valueLabel: type == GemsSensorType.aglr ? 'Tinggi muka air' : 'Debit',
      // Garis batas & status hanya untuk data harian jam 00.00.
      statusConfig: daily ? statusConfig : null,
      daily: daily,
    );
  }

  @override
  Widget build(BuildContext context) {
    final value = latest.value!;
    final chartPoints = readings.reversed.toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: type.color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: type.color.withValues(alpha: 0.16)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: type.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(type.icon, color: type.color, size: 23),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      type.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: type.color,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          value.toStringAsFixed(
                            type == GemsSensorType.aglr ? 2 : 1,
                          ),
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF10262E),
                            height: 1,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            unit,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF4C6470),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      daily
                          ? 'Nilai 00.00 · ${_rowDate(latest.timestamp)}'
                          : 'Update ${formatDate(latest.timestamp)}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF7B93A0),
                      ),
                    ),
                  ],
                ),
              ),
              // Status AGLR (AMAN/RAWAN/KRITIS/RUSAK) hanya berlaku untuk
              // data harian jam 00.00, jadi tidak ditampilkan di mode
              // realtime (24 jam / 7 hari / 30 hari / Semua).
              if (type == GemsSensorType.aglr)
                if (daily && levelStatus != null)
                  StatusPill(
                    text: levelStatus!.label,
                    color: levelStatus!.color,
                    softColor: levelStatus!.softColor,
                  )
                else
                  const SizedBox.shrink()
              else if (status != null)
                StatusPill(
                  text: status!,
                  color: _statusColor(status!),
                  softColor: _statusColor(status!).withValues(alpha: 0.12),
                ),
            ],
          ),
        ),
        if (statusConfig != null && daily) ...[
          const SizedBox(height: 14),
          _ThresholdCard(
            config: statusConfig!,
            active: levelStatus,
            statusDaily: statusDaily,
            unit: unit,
          ),
        ],
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE4EBEF)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        daily ? 'Tren harian (jam 00.00)' : 'Tren bacaan',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: IconButton(
                        key: const Key('gems_trend_fullscreen'),
                        padding: EdgeInsets.zero,
                        iconSize: 20,
                        color: type.color,
                        tooltip: 'Layar penuh',
                        onPressed: () => _openFullscreen(context, chartPoints),
                        icon: const Icon(Icons.open_in_full_rounded),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _openFullscreen(context, chartPoints),
                child: SizedBox(
                  height: 110,
                  child: _Sparkline(readings: chartPoints, color: type.color),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE4EBEF)),
          ),
          child: Column(
            children: [
              for (var i = 0; i < math.min(5, readings.length); i++) ...[
                if (i > 0) const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      if (daily && statusConfig != null) ...[
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: statusConfig!
                                .resolve(readings[i].value!)
                                .color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Text(
                          _rowDate(readings[i].timestamp),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF4C6470),
                          ),
                        ),
                      ),
                      Text(
                        '${readings[i].value!.toStringAsFixed(type == GemsSensorType.aglr ? 2 : 1)} $unit',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF10262E),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Color _statusColor(String value) {
    final normalized = value.toLowerCase();
    if (normalized.contains('aman') ||
        normalized.contains('normal') ||
        normalized.contains('low') ||
        normalized.contains('high')) {
      return AppColors.aktif;
    }
    if (normalized.contains('rawan') || normalized.contains('waspada')) {
      return const Color(0xFFEF8C1A);
    }
    if (normalized.contains('kritis') || normalized.contains('rusak')) {
      return AppColors.tidakAktif;
    }
    return AppColors.primary;
  }
}

class _WaterQualityPanel extends StatelessWidget {
  const _WaterQualityPanel({
    required this.latest,
    required this.readings,
    required this.formatDate,
  });

  final GemsReadingPoint latest;
  final List<GemsReadingPoint> readings;
  final String Function(DateTime?) formatDate;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: GemsSensorType.waterQuality.color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: GemsSensorType.waterQuality.color.withValues(alpha: 0.16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                GemsSensorType.waterQuality.icon,
                size: 20,
                color: GemsSensorType.waterQuality.color,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Parameter terakhir',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF10262E),
                  ),
                ),
              ),
              Text(
                formatDate(latest.timestamp),
                style: const TextStyle(
                  fontSize: 10.5,
                  color: Color(0xFF7B93A0),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in GemsReadingPoint.waterQualityFields.entries)
                _WaterQualityValue(
                  label: entry.value,
                  value: latest.metrics[entry.key],
                  unit: GemsReadingPoint.waterQualityUnits[entry.key] ?? '',
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '${readings.length} data water quality tersedia pada rentang ini.',
            style: const TextStyle(fontSize: 10.5, color: Color(0xFF7B93A0)),
          ),
        ],
      ),
    );
  }
}

class _WaterQualityValue extends StatelessWidget {
  const _WaterQualityValue({
    required this.label,
    required this.value,
    required this.unit,
  });

  final String label;
  final double? value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final valid = isValidGemsValue(value);
    return Container(
      width: 148,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: Color(0xFF7B93A0)),
          ),
          const SizedBox(height: 2),
          Text(
            valid ? '${value!.toStringAsFixed(2)} $unit'.trim() : '-',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF10262E),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kurangi jumlah titik grafik agar rentang "Semua" tetap ringan saat
/// dilukis di kanvas.
List<double> _sampleValues(List<double> values, {int maxPoints = 300}) {
  if (values.length <= maxPoints) return values;
  final step = values.length / maxPoints;
  final sampled = <double>[];
  for (var i = 0; i < maxPoints; i++) {
    sampled.add(values[(i * step).floor()]);
  }
  sampled[sampled.length - 1] = values.last;
  return sampled;
}

class _Sparkline extends StatelessWidget {
  const _Sparkline({required this.readings, required this.color});

  final List<GemsReadingPoint> readings;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final values = _sampleValues(
      readings
          .map((reading) => reading.value)
          .whereType<double>()
          .where(isValidGemsValue)
          .toList(),
    );
    if (values.length < 2) {
      return const Center(
        child: Text(
          'Data belum cukup untuk menampilkan tren.',
          style: TextStyle(fontSize: 11.5, color: Color(0xFF7B93A0)),
        ),
      );
    }
    return CustomPaint(
      painter: _SparklinePainter(values: values, color: color),
      child: const SizedBox.expand(),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter({required this.values, required this.color});

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0 || size.height <= 0) return;

    final minValue = values.reduce(math.min);
    final maxValue = values.reduce(math.max);
    final span = maxValue - minValue;
    final range = span == 0 ? 1.0 : span;
    const padding = 8.0;
    final width = size.width - padding * 2;
    final height = size.height - padding * 2;

    final gridPaint = Paint()
      ..color = const Color(0xFFE4EBEF)
      ..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      final y = padding + height * i / 2;
      canvas.drawLine(
        Offset(padding, y),
        Offset(size.width - padding, y),
        gridPaint,
      );
    }

    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = padding + width * i / math.max(1, values.length - 1);
      final y = padding + height * (1 - (values[i] - minValue) / range);
      points.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final previous = points[i - 1];
      final current = points[i];
      final midX = (previous.dx + current.dx) / 2;
      linePath.cubicTo(
        midX,
        previous.dy,
        midX,
        current.dy,
        current.dx,
        current.dy,
      );
    }

    final fillPath = Path.from(linePath)
      ..lineTo(points.last.dx, size.height - padding)
      ..lineTo(points.first.dx, size.height - padding)
      ..close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.25),
            color.withValues(alpha: 0.01),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      linePath,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(points.last, 3.5, Paint()..color = color);
    canvas.drawCircle(points.last, 1.6, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}

class _DetailInfo extends StatelessWidget {
  const _DetailInfo({required this.detail, required this.formatDate});

  final GemsDeviceDetail detail;
  final String Function(DateTime?) formatDate;

  @override
  Widget build(BuildContext context) {
    final sensors = detail.sensors;
    if (sensors.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Informasi Perangkat',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          if (detail.locationLabel.isNotEmpty) ...[
            const SizedBox(height: 8),
            _InfoRow(
              icon: Icons.place_rounded,
              label: 'Lokasi',
              value: detail.locationLabel,
            ),
          ],
          for (final type in sensors) ...[
            const SizedBox(height: 8),
            _InfoRow(
              icon: type.icon,
              label: '${type.label} terakhir',
              value: formatDate(parseGemsDate(detail.sensorLastSeen(type))),
            ),
          ],
          if (detail.vendorName != null) ...[
            const SizedBox(height: 8),
            _InfoRow(
              icon: Icons.business_rounded,
              label: 'Vendor',
              value: detail.vendorName!,
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.primary),
        const SizedBox(width: 8),
        SizedBox(
          width: 112,
          child: Text(
            label,
            style: const TextStyle(fontSize: 11.5, color: Color(0xFF7B93A0)),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF10262E),
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: Color(0xFF7B93A0)),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.tidakAktifSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppColors.tidakAktif),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}

/// Kartu "Ambang Batas Status": judul + status yang berlaku, batang ambang
/// berwarna (AMAN → RUSAK) dengan penanda posisi nilai 00.00 terakhir, dan
/// keterangan rentang tiap status.
class _ThresholdCard extends StatelessWidget {
  const _ThresholdCard({
    required this.config,
    required this.active,
    required this.statusDaily,
    required this.unit,
  });

  final GemsStatusConfig config;
  final GemsLevelStatus? active;
  final GemsDailyReading? statusDaily;
  final String unit;

  static final _dayFormat = DateFormat('dd MMM yyyy');
  static final _timeFormat = DateFormat('dd MMM HH:mm');

  @override
  Widget build(BuildContext context) {
    final daily = statusDaily;
    final statuses = [
      for (final status in GemsLevelStatus.values)
        if (config.ranges.containsKey(status)) status,
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE4EBEF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.speed_rounded,
                size: 18,
                color: Color(0xFF4C6470),
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Ambang Batas Status',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF10262E),
                  ),
                ),
              ),
              if (active != null)
                StatusPill(
                  text: active!.label,
                  color: active!.color,
                  softColor: active!.softColor,
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (daily != null)
            Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Nilai jam 00.00 · '),
                  TextSpan(
                    text: _dayFormat.format(daily.day),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const TextSpan(text: ' · '),
                  TextSpan(
                    text: '${_fmt(daily.value)} $unit',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: active?.color ?? const Color(0xFF10262E),
                    ),
                  ),
                  if (daily.sourceTime != daily.day)
                    TextSpan(
                      text:
                          '\nDiambil dari bacaan '
                          '${_timeFormat.format(daily.sourceTime)}',
                      style: const TextStyle(fontSize: 10.5),
                    ),
                ],
              ),
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: Color(0xFF7B93A0),
              ),
            )
          else
            const Text(
              'Status dihitung dari nilai jam 00.00 terakhir.',
              style: TextStyle(fontSize: 11.5, color: Color(0xFF7B93A0)),
            ),
          const SizedBox(height: 14),
          _ThresholdGauge(
            config: config,
            statuses: statuses,
            value: daily?.value,
            active: active,
            unit: unit,
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < statuses.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _ThresholdLegendItem(
                    status: statuses[i],
                    range: config.ranges[statuses[i]]!,
                    unit: unit,
                    active: statuses[i] == active,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Angka ringkas: 25.00 → "25", 17.20 → "17.2", 17.06 → "17.06".
String _fmt(double? v) {
  if (v == null) return '…';
  var text = v.toStringAsFixed(2);
  if (text.contains('.')) {
    text = text
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }
  return text;
}

/// Batang berwarna AMAN → RUSAK; lebar tiap ruas sesuai rentangnya,
/// dengan penanda di posisi nilai 00.00 terakhir.
class _ThresholdGauge extends StatelessWidget {
  const _ThresholdGauge({
    required this.config,
    required this.statuses,
    required this.value,
    required this.active,
    required this.unit,
  });

  final GemsStatusConfig config;
  final List<GemsLevelStatus> statuses;
  final double? value;
  final GemsLevelStatus? active;
  final String unit;

  /// Bobot lebar ruas: rentang (max - min); ruas tanpa batas lengkap dapat
  /// bobot rata-rata agar tetap terlihat.
  List<double> get _weights {
    final spans = [
      for (final s in statuses)
        switch (config.ranges[s]!) {
          GemsStatusRange(:final min?, :final max?) when max > min => max - min,
          _ => null,
        },
    ];
    final known = spans.whereType<double>();
    final fallback = known.isEmpty
        ? 1.0
        : known.reduce((a, b) => a + b) / known.length;
    // Ruas terlalu sempit tetap diberi lebar minimum supaya terbaca.
    final total = [
      for (final s in spans) s ?? fallback,
    ].reduce((a, b) => a + b);
    return [for (final s in spans) math.max(s ?? fallback, total * 0.12)];
  }

  /// Posisi penanda (0..1) dengan interpolasi di dalam ruas yang memuatnya.
  double? _markerFraction(List<double> weights) {
    final v = value;
    if (v == null || active == null) return null;
    final total = weights.reduce((a, b) => a + b);
    var start = 0.0;
    for (var i = 0; i < statuses.length; i++) {
      final w = weights[i];
      if (statuses[i] == active) {
        final range = config.ranges[statuses[i]]!;
        final min = range.min;
        final max = range.max;
        var t = 0.5;
        if (min != null && max != null && max > min) {
          t = ((v - min) / (max - min)).clamp(0.0, 1.0);
        }
        return ((start + w * t) / total).clamp(0.0, 1.0);
      }
      start += w;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final weights = _weights;
    final fraction = _markerFraction(weights);
    const barHeight = 10.0;
    const bubbleHeight = 22.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final markerX = fraction == null ? null : fraction * width;
        const bubbleWidth = 64.0;
        final bubbleLeft = markerX == null
            ? 0.0
            : (markerX - bubbleWidth / 2).clamp(0.0, width - bubbleWidth);
        final color = active?.color ?? AppColors.primary;

        return SizedBox(
          height: bubbleHeight + 6 + barHeight + 4,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: bubbleHeight + 6,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(barHeight),
                  child: Row(
                    children: [
                      for (var i = 0; i < statuses.length; i++) ...[
                        if (i > 0) const SizedBox(width: 2),
                        Expanded(
                          flex: (weights[i] * 1000).round().clamp(1, 1 << 30),
                          child: Container(
                            height: barHeight,
                            color: statuses[i].color.withValues(
                              alpha: active == null || statuses[i] == active
                                  ? 1
                                  : 0.35,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (markerX != null) ...[
                // Gelembung nilai di atas batang.
                Positioned(
                  left: bubbleLeft,
                  top: 0,
                  width: bubbleWidth,
                  height: bubbleHeight,
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${_fmt(value)} $unit',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                // Penanda bulat di batang.
                Positioned(
                  left: markerX - 9,
                  top: bubbleHeight + 6 + barHeight / 2 - 9,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: color, width: 4),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
                // Ekor kecil dari gelembung ke penanda.
                Positioned(
                  left: markerX - 1,
                  top: bubbleHeight,
                  child: Container(width: 2, height: 6, color: color),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ThresholdLegendItem extends StatelessWidget {
  const _ThresholdLegendItem({
    required this.status,
    required this.range,
    required this.unit,
    required this.active,
  });

  final GemsLevelStatus status;
  final GemsStatusRange range;
  final String unit;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      decoration: BoxDecoration(
        color: active ? status.softColor : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: active ? status.color : Colors.transparent,
          width: 1.4,
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: status.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  status.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: active ? status.color : const Color(0xFF4C6470),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${_fmt(range.min)}–${_fmt(range.max)} $unit',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active
                    ? const Color(0xFF10262E)
                    : const Color(0xFF7B93A0),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tombol bintang: tambah/hapus alat dari daftar pantauan (disimpan di HP).
class _FavoriteButton extends StatelessWidget {
  const _FavoriteButton({required this.kodeIntegrasi});

  final String kodeIntegrasi;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<GemsFavoritesStore>();
    final favorite = store.contains(kodeIntegrasi);
    return IconButton(
      key: const Key('gems_device_favorite'),
      tooltip: favorite ? 'Berhenti memantau' : 'Pantau alat ini',
      visualDensity: VisualDensity.compact,
      icon: Icon(
        favorite ? Icons.star_rounded : Icons.star_outline_rounded,
        color: favorite ? const Color(0xFFF5B301) : const Color(0xFF7B93A0),
      ),
      onPressed: () async {
        final messenger = ScaffoldMessenger.maybeOf(context);
        final added = await store.toggle(kodeIntegrasi);
        messenger
          ?..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                added
                    ? 'Alat ditambahkan ke daftar pantauan.'
                    : 'Alat dihapus dari daftar pantauan.',
              ),
              duration: const Duration(seconds: 2),
            ),
          );
      },
    );
  }
}

/// Peringatan bila alat sudah lama tidak mengirim data.
class _NotUpdatingBanner extends StatelessWidget {
  const _NotUpdatingBanner({
    required this.lastReading,
    required this.referenceTime,
    required this.formatDate,
  });

  final DateTime? lastReading;
  final DateTime referenceTime;
  final String Function(DateTime?) formatDate;

  @override
  Widget build(BuildContext context) {
    final color = GemsLiveState.stale.color;
    final last = lastReading;
    return Container(
      key: const Key('gems_not_updating_banner'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: GemsLiveState.stale.softColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.portable_wifi_off_rounded, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  last == null
                      ? 'Alat belum pernah mengirim data'
                      : 'Alat tidak mengirim data '
                            '${gemsAgeLabel(referenceTime.difference(last))}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                if (last != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Data terakhir ${formatDate(last)}. Nilai yang tampil '
                    'adalah data lama.',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF4C6470),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

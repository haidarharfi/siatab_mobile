import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_lottie_loading.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/gems_api_client.dart';
import '../../../models/gems.dart';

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
          final readings = await widget.client.fetchReadings(
            detail.featureIdFor(type),
            type,
            range: _rangeFor(type),
          );
          return MapEntry(type, readings);
        }),
      );

      if (!mounted) return;
      setState(() {
        _detail = detail;
        _readings
          ..clear()
          ..addEntries(results);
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
    final readings = _readings[type] ?? const <GemsReadingPoint>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _RangeChips(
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
            unit: type == GemsSensorType.aglr
                ? 'm'
                : (widget.well.flowUnit ?? 'l/s'),
            formatDate: _formatDate,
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
  const _RangeChips({required this.selected, required this.onChanged});

  final String selected;
  final ValueChanged<String> onChanged;

  static const _options = <(String, String)>[
    ('1d', '24 jam'),
    ('7d', '7 hari'),
    ('30d', '30 hari'),
    ('all', 'Semua'),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final option in _options)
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
  });

  final GemsSensorType type;
  final GemsReadingPoint latest;
  final List<GemsReadingPoint> readings;
  final String? status;
  final String unit;
  final String Function(DateTime?) formatDate;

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
                      'Update ${formatDate(latest.timestamp)}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF7B93A0),
                      ),
                    ),
                  ],
                ),
              ),
              if (status != null)
                StatusPill(
                  text: status!,
                  color: _statusColor(status!),
                  softColor: _statusColor(status!).withValues(alpha: 0.12),
                ),
            ],
          ),
        ),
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
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  'Tren bacaan',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 110,
                child: _Sparkline(readings: chartPoints, color: type.color),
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
                      Expanded(
                        child: Text(
                          formatDate(readings[i].timestamp),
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

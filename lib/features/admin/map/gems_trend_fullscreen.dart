import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../models/gems.dart';

/// Grafik tren bacaan GeMS layar penuh (landscape) dengan sumbu nilai &
/// waktu, tooltip saat grafik disentuh, serta zoom/geser horizontal.
class GemsTrendFullscreenPage extends StatefulWidget {
  const GemsTrendFullscreenPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.readings,
    required this.color,
    required this.unit,
    required this.decimals,
    required this.valueLabel,
    this.statusConfig,
    this.daily = false,
  });

  /// Ambang batas AMAN/RAWAN/KRITIS/RUSAK (khusus AGLR); null = tanpa garis.
  final GemsStatusConfig? statusConfig;

  /// true = data harian jam 00.00 (satu titik per hari).
  final bool daily;

  final String title;
  final String subtitle;

  /// Bacaan urut dari yang terlama ke terbaru.
  final List<GemsReadingPoint> readings;
  final Color color;
  final String unit;
  final int decimals;

  /// Nama besaran untuk judul sumbu nilai, mis. "Tinggi muka air".
  final String valueLabel;

  /// Buka halaman layar penuh dari [context].
  static Future<void> open(
    BuildContext context, {
    required String title,
    required String subtitle,
    required List<GemsReadingPoint> readings,
    required Color color,
    required String unit,
    required int decimals,
    required String valueLabel,
    GemsStatusConfig? statusConfig,
    bool daily = false,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => GemsTrendFullscreenPage(
          title: title,
          subtitle: subtitle,
          readings: readings,
          color: color,
          unit: unit,
          decimals: decimals,
          valueLabel: valueLabel,
          statusConfig: statusConfig,
          daily: daily,
        ),
      ),
    );
  }

  @override
  State<GemsTrendFullscreenPage> createState() =>
      _GemsTrendFullscreenPageState();
}

/// Batas titik yang digambar agar tetap ringan di perangkat low-end.
const _maxPoints = 1500;

class _GemsTrendFullscreenPageState extends State<GemsTrendFullscreenPage> {
  final _transform = TransformationController();
  late final _ChartSeries _series = _ChartSeries.from(widget.readings);
  bool _zoomed = false;

  /// Area yang dijadikan gambar saat "Bagikan gambar grafik".
  final _captureKey = GlobalKey();

  /// true sebentar saat mengambil gambar: tombol-tombol disembunyikan.
  bool _capturing = false;
  bool _exporting = false;

  /// false = hanya garis batas yang dekat dengan data (seperti website);
  /// true = semua garis AMAN/RAWAN/KRITIS/RUSAK.
  bool _showAllThresholds = false;

  GemsStatusConfig? get _config {
    final config = widget.statusConfig;
    return config == null || config.isEmpty ? null : config;
  }

  /// Skala zoom horizontal, dibulatkan agar label sumbu waktu hanya dihitung
  /// ulang saat zoom berubah cukup jauh.
  double _scale = 1;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _transform.addListener(_onTransformChanged);
  }

  @override
  void dispose() {
    _transform
      ..removeListener(_onTransformChanged)
      ..dispose();
    // Kembali ke tegak, lalu lepaskan kunci orientasi seperti semula.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    Future<void>.delayed(const Duration(milliseconds: 600), () {
      SystemChrome.setPreferredOrientations(const []);
    });
    super.dispose();
  }

  void _onTransformChanged() {
    final raw = _transform.value.getMaxScaleOnAxis();
    final zoomed = raw > 1.01;
    // Bulatkan ke langkah ~15% supaya tidak rebuild di setiap frame cubit.
    final bucket = math.pow(1.15, (math.log(raw) / math.log(1.15)).round());
    final scale = bucket.toDouble();
    if (zoomed != _zoomed || scale != _scale) {
      setState(() {
        _zoomed = zoomed;
        _scale = scale;
      });
    }
  }

  String get _fileStem {
    final safe = '${widget.title} ${widget.subtitle}'
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    return 'GeMS_${safe}_$stamp';
  }

  Future<void> _export(_ExportKind kind) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final dir = await getTemporaryDirectory();
      final XFile file;
      if (kind == _ExportKind.image) {
        file = await _captureImage(dir);
      } else {
        file = await _writeCsv(dir);
      }
      if (!mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [file],
          subject: '${widget.title} — ${widget.subtitle}',
          text: '${widget.title} — ${widget.subtitle} (SIATAB)',
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyiapkan berkas: $error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _exporting = false;
          _capturing = false;
        });
      }
    }
  }

  Future<XFile> _captureImage(Directory dir) async {
    setState(() => _capturing = true);
    // Tunggu satu frame supaya tombol sudah tersembunyi di gambar.
    await WidgetsBinding.instance.endOfFrame;
    final boundary =
        _captureKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.5);
    if (mounted) setState(() => _capturing = false);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final path = '${dir.path}/$_fileStem.png';
    await File(path).writeAsBytes(bytes!.buffer.asUint8List());
    return XFile(path, mimeType: 'image/png');
  }

  Future<XFile> _writeCsv(Directory dir) async {
    final format = DateFormat('yyyy-MM-dd HH:mm:ss');
    final header = '${widget.valueLabel} (${widget.unit})'.replaceAll(',', ' ');
    final buffer = StringBuffer()
      ..writeln('# ${widget.title} - ${widget.subtitle}'.replaceAll(',', ' '))
      ..writeln(_config == null ? 'Waktu,$header' : 'Waktu,$header,Status');
    for (final reading in widget.readings) {
      final value = reading.value;
      if (!isValidGemsValue(value)) continue;
      final time = reading.timestamp;
      final status = _config?.resolve(value!).label;
      buffer.writeln(
        '${time == null ? '' : format.format(time)},'
        '${value!.toStringAsFixed(widget.decimals + 1)}'
        '${status == null ? '' : ',$status'}',
      );
    }
    final path = '${dir.path}/$_fileStem.csv';
    // BOM agar Excel membaca UTF-8 dengan benar.
    await File(path).writeAsString('\uFEFF$buffer');
    return XFile(path, mimeType: 'text/csv');
  }

  String _formatValue(double value) =>
      '${value.toStringAsFixed(widget.decimals)} ${widget.unit}';

  @override
  Widget build(BuildContext context) {
    final series = _series;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: RepaintBoundary(
          key: _captureKey,
          child: ColoredBox(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
              child: Column(
                children: [
                  _Header(
                    title: widget.title,
                    subtitle: widget.subtitle,
                    color: widget.color,
                    zoomed: _zoomed,
                    capturing: _capturing,
                    exporting: _exporting,
                    canExport: series.spots.length >= 2,
                    onResetZoom: () => _transform.value = Matrix4.identity(),
                    onExport: _export,
                    showAllThresholds: _config == null
                        ? null
                        : _showAllThresholds,
                    onToggleThresholds: () => setState(
                      () => _showAllThresholds = !_showAllThresholds,
                    ),
                  ),
                  if (series.spots.length >= 2) ...[
                    const SizedBox(height: 6),
                    _StatsRow(
                      items: [
                        (
                          widget.daily ? 'Terakhir (00.00)' : 'Terakhir',
                          _formatValue(series.spots.last.y),
                        ),
                        if (_config != null && widget.daily)
                          (
                            'Status',
                            _config!.resolve(series.spots.last.y).label,
                          ),
                        ('Min', _formatValue(series.minValue)),
                        ('Maks', _formatValue(series.maxValue)),
                        (
                          widget.daily ? 'Jumlah hari' : 'Jumlah data',
                          '${series.totalCount}',
                        ),
                      ],
                    ),
                    if (_config != null) ...[
                      const SizedBox(height: 6),
                      _ThresholdLegend(
                        config: _config!,
                        unit: widget.unit,
                        active: widget.daily
                            ? _config!.resolve(series.spots.last.y)
                            : null,
                      ),
                    ],
                    const SizedBox(height: 10),
                    Expanded(child: _buildChart(series)),
                    const SizedBox(height: 4),
                    Text(
                      _capturing
                          ? 'Sumber: SIATAB · diekspor '
                                '${DateFormat('dd MMM yyyy HH:mm').format(DateTime.now())}'
                          : 'Sentuh grafik untuk melihat nilai · cubit dua jari '
                                'untuk zoom · geser untuk berpindah waktu',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF7B93A0),
                      ),
                    ),
                  ] else
                    const Expanded(
                      child: Center(
                        child: Text(
                          'Data belum cukup untuk menampilkan tren.',
                          style: TextStyle(color: Color(0xFF7B93A0)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Garis batas status (di nilai maks tiap status, seperti website).
  /// Default hanya yang dekat dengan data supaya grafik tidak gepeng.
  List<(GemsLevelStatus, double)> _thresholdLines(_ChartSeries series) {
    final config = _config;
    if (config == null) return const [];
    final spread = math.max(0.02, series.maxValue - series.minValue);
    final margin = math.max(0.5, spread * 2);
    return [
      for (final entry in config.ranges.entries)
        if (entry.value.max != null &&
            (_showAllThresholds ||
                (entry.value.max! >= series.minValue - margin &&
                    entry.value.max! <= series.maxValue + margin)))
          (entry.key, entry.value.max!),
    ];
  }

  Widget _buildChart(_ChartSeries series) {
    final thresholds = _thresholdLines(series);
    final lowValue = [
      series.minValue,
      for (final t in thresholds) t.$2,
    ].reduce(math.min);
    final highValue = [
      series.maxValue,
      for (final t in thresholds) t.$2,
    ].reduce(math.max);
    // Sumbu nilai: kelipatan bulat (1 / 2 / 2.5 / 5 x 10^n).
    final yStep = _niceStep(
      highValue == lowValue
          ? math.max(highValue.abs() * 0.05, 0.1)
          : (highValue - lowValue) / 5,
    );
    var minY = (lowValue / yStep).floor() * yStep;
    var maxY = (highValue / yStep).ceil() * yStep;
    if (maxY - minY < yStep) maxY = minY + yStep;
    // Sedikit ruang di atas/bawah agar puncak & lembah tidak menempel tepi.
    if (highValue > maxY - yStep * 0.1) maxY += yStep;
    if (lowValue < minY + yStep * 0.1) minY -= yStep;
    final yDecimals = _decimalsFor(yStep);

    // Sumbu waktu: jam bulat, menyesuaikan tingkat zoom.
    final minX = series.spots.first.x;
    final maxX = series.spots.last.x;
    final xSpan = math.max(maxX - minX, 1.0);
    final xStep = series.hasTime
        ? _niceMinutes(
            math.max(widget.daily ? 1440.0 : 0.0, xSpan / _scale / 6),
          )
        : math.max(1.0, _niceStep(xSpan / _scale / 6).roundToDouble());

    final timeFormat = DateFormat('HH:mm');
    final dayFormat = DateFormat('dd MMM');
    final tooltipFormat = DateFormat(
      widget.daily ? "dd MMM yyyy '00.00'" : 'dd MMM yyyy HH:mm',
    );
    final config = _config;

    bool isMajor(double value, double step) {
      final ratio = value / step;
      return (ratio - ratio.round()).abs() < 1e-6;
    }

    String xLabel(double x, TitleMeta meta) {
      if (!series.hasTime) return '${x.round() + 1}';
      final time = series.timeAt(x);
      if (xStep >= 1440) return dayFormat.format(time);
      final firstLabel = x - xStep < meta.min - 1e-6;
      final newDay = time.hour == 0 && time.minute == 0;
      return firstLabel || newDay
          ? '${timeFormat.format(time)}\n${dayFormat.format(time)}'
          : timeFormat.format(time);
    }

    const axisStyle = TextStyle(fontSize: 10.5, color: Color(0xFF4C6470));
    const axisNameStyle = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w600,
      color: Color(0xFF4C6470),
    );
    const gridColor = Color(0xFFE4EBEF);
    const axisColor = Color(0xFF7B93A0);
    const majorTick = 7.0;
    const minorTick = 4.0;

    return LineChart(
      transformationConfig: FlTransformationConfig(
        scaleAxis: FlScaleAxis.horizontal,
        minScale: 1,
        maxScale: 30,
        transformationController: _transform,
      ),
      LineChartData(
        minX: minX,
        maxX: maxX,
        minY: minY,
        maxY: maxY,
        clipData: const FlClipData.all(),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            for (final (status, value) in thresholds)
              HorizontalLine(
                y: value,
                color: status.color.withValues(alpha: 0.85),
                strokeWidth: 1.4,
                dashArray: const [6, 4],
                label: HorizontalLineLabel(
                  show: true,
                  alignment: Alignment.topRight,
                  padding: const EdgeInsets.only(right: 6, bottom: 2),
                  style: TextStyle(
                    color: status.color,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                  labelResolver: (line) =>
                      '${status.label} ${line.y.toStringAsFixed(1)} ${widget.unit}',
                ),
              ),
          ],
        ),
        gridData: FlGridData(
          drawVerticalLine: true,
          horizontalInterval: yStep,
          verticalInterval: xStep,
          getDrawingHorizontalLine: (_) =>
              const FlLine(color: gridColor, strokeWidth: 1),
          getDrawingVerticalLine: (_) =>
              const FlLine(color: gridColor, strokeWidth: 1),
        ),
        borderData: FlBorderData(
          show: true,
          border: const Border(
            left: BorderSide(color: axisColor, width: 1.4),
            bottom: BorderSide(color: axisColor, width: 1.4),
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            axisNameWidget: Text(
              '${widget.valueLabel} (${widget.unit})',
              style: axisNameStyle,
            ),
            axisNameSize: 20,
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 62,
              // Setengah langkah: kelipatan penuh = tick panjang + angka,
              // sisanya = tick pendek (seperti mistar).
              interval: yStep / 2,
              getTitlesWidget: (value, meta) {
                final major = isMajor(value, yStep);
                if (!major && !isMajor(value, yStep / 2)) {
                  return const SizedBox.shrink();
                }
                return SideTitleWidget(
                  meta: meta,
                  space: 0,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (major)
                        Text(
                          value.toStringAsFixed(yDecimals),
                          style: axisStyle,
                        ),
                      const SizedBox(width: 4),
                      Container(
                        width: major ? majorTick : minorTick,
                        height: 1.4,
                        color: axisColor,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            axisNameWidget: Text(
              series.hasTime ? 'Waktu' : 'Urutan data',
              style: axisNameStyle,
            ),
            axisNameSize: 18,
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              interval: xStep / 2,
              getTitlesWidget: (value, meta) {
                final major = isMajor(value, xStep);
                if (!major && !isMajor(value, xStep / 2)) {
                  return const SizedBox.shrink();
                }
                return SideTitleWidget(
                  meta: meta,
                  space: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 1.4,
                        height: major ? majorTick : minorTick,
                        color: axisColor,
                      ),
                      if (major) ...[
                        const SizedBox(height: 3),
                        Text(
                          xLabel(value, meta),
                          textAlign: TextAlign.center,
                          style: axisStyle.copyWith(height: 1.15),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          handleBuiltInTouches: true,
          getTouchedSpotIndicator: (bar, indexes) => [
            for (final _ in indexes)
              TouchedSpotIndicatorData(
                FlLine(
                  color: widget.color.withValues(alpha: 0.5),
                  strokeWidth: 1.2,
                  dashArray: const [4, 4],
                ),
                FlDotData(
                  getDotPainter: (spot, percent, bar, index) =>
                      FlDotCirclePainter(
                        radius: 4.5,
                        color: Colors.white,
                        strokeWidth: 2.5,
                        strokeColor: widget.color,
                      ),
                ),
              ),
          ],
          touchTooltipData: LineTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            maxContentWidth: 220,
            tooltipBorderRadius: BorderRadius.circular(10),
            getTooltipColor: (_) => const Color(0xFF10262E),
            getTooltipItems: (spots) => [
              for (final spot in spots)
                LineTooltipItem(
                  _formatValue(spot.y),
                  const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                  children: [
                    if (config != null)
                      TextSpan(
                        text: '  ${config.resolve(spot.y).label}',
                        style: TextStyle(
                          color: config.resolve(spot.y).color,
                          fontWeight: FontWeight.w800,
                          fontSize: 11.5,
                        ),
                      ),
                    TextSpan(
                      text: series.hasTime
                          ? '\n${tooltipFormat.format(series.timeAt(spot.x))}'
                          : '\nData ke-${spot.x.round() + 1}',
                      style: const TextStyle(
                        color: Color(0xFFB9CBD3),
                        fontWeight: FontWeight.w500,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: series.spots,
            color: widget.color,
            barWidth: 2,
            isCurved: false,
            // Harian: titik diberi warna sesuai status hari itu.
            dotData: FlDotData(
              show: widget.daily,
              getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
                radius: 3.6,
                color: config?.resolve(spot.y).color ?? widget.color,
                strokeWidth: 1.2,
                strokeColor: Colors.white,
              ),
            ),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  widget.color.withValues(alpha: 0.22),
                  widget.color.withValues(alpha: 0.02),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Langkah "bulat" terdekat (1 / 2 / 2.5 / 5 x 10^n) yang >= [raw].
double _niceStep(double raw) {
  if (raw <= 0 || !raw.isFinite) return 1;
  final exponent = (math.log(raw) / math.ln10).floor();
  final base = math.pow(10, exponent).toDouble();
  final fraction = raw / base;
  final nice = fraction <= 1
      ? 1.0
      : fraction <= 2
      ? 2.0
      : fraction <= 2.5
      ? 2.5
      : fraction <= 5
      ? 5.0
      : 10.0;
  return nice * base;
}

/// Jumlah desimal minimum agar kelipatan [step] tampil tepat.
int _decimalsFor(double step) {
  for (var d = 0; d <= 4; d++) {
    final scaled = step * math.pow(10, d);
    if ((scaled - scaled.round()).abs() < 1e-6) return d;
  }
  return 4;
}

/// Interval waktu (menit) yang lazim dibaca: 5 menit s/d 30 hari.
double _niceMinutes(double raw) {
  const options = <double>[
    5, 10, 15, 30, 60, 120, 180, 240, 360, 720, //
    1440, 2880, 4320, 10080, 20160, 43200,
  ];
  for (final option in options) {
    if (option >= raw) return option;
  }
  return options.last;
}

/// Titik grafik siap pakai. Sumbu X memakai menit sejak tengah malam hari
/// bacaan pertama (atau urutan data bila timestamp tidak tersedia).
class _ChartSeries {
  _ChartSeries({
    required this.spots,
    required this.origin,
    required this.minValue,
    required this.maxValue,
    required this.totalCount,
  });

  factory _ChartSeries.from(List<GemsReadingPoint> readings) {
    final valid = readings
        .where((r) => isValidGemsValue(r.value))
        .toList(growable: false);
    final withTime = valid.where((r) => r.timestamp != null).toList();
    final useTime = valid.isNotEmpty && withTime.length == valid.length;
    final source = useTime ? withTime : valid;
    // Titik nol sumbu waktu = tengah malam hari pertama, sehingga kelipatan
    // menit (mis. 180) jatuh tepat di jam bulat (00:00, 03:00, ...).
    final first = useTime ? source.first.timestamp! : null;
    final origin = first == null
        ? null
        : first.isUtc
        ? DateTime.utc(first.year, first.month, first.day)
        : DateTime(first.year, first.month, first.day);

    var spots = <FlSpot>[
      for (var i = 0; i < source.length; i++)
        FlSpot(
          useTime
              ? source[i].timestamp!.difference(origin!).inSeconds / 60
              : i.toDouble(),
          source[i].value!,
        ),
    ];
    if (spots.length > _maxPoints) {
      final step = spots.length / _maxPoints;
      spots = [
        for (var i = 0; i < _maxPoints; i++) spots[(i * step).floor()],
        spots.last,
      ];
    }

    final values = source.map((r) => r.value!);
    return _ChartSeries(
      spots: spots,
      origin: origin,
      minValue: values.isEmpty ? 0 : values.reduce(math.min),
      maxValue: values.isEmpty ? 0 : values.reduce(math.max),
      totalCount: source.length,
    );
  }

  final List<FlSpot> spots;
  final DateTime? origin;
  final double minValue;
  final double maxValue;
  final int totalCount;

  bool get hasTime => origin != null;

  DateTime timeAt(double x) => origin!.add(Duration(seconds: (x * 60).round()));
}

enum _ExportKind { image, csv }

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.zoomed,
    required this.capturing,
    required this.exporting,
    required this.canExport,
    required this.onResetZoom,
    required this.onExport,
    required this.showAllThresholds,
    required this.onToggleThresholds,
  });

  /// null = alat tanpa ambang batas (tombol disembunyikan).
  final bool? showAllThresholds;
  final VoidCallback onToggleThresholds;

  final String title;
  final String subtitle;
  final Color color;
  final bool zoomed;
  final bool capturing;
  final bool exporting;
  final bool canExport;
  final VoidCallback onResetZoom;
  final ValueChanged<_ExportKind> onExport;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (!capturing) ...[
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Tutup',
          ),
          const SizedBox(width: 4),
        ] else
          const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        if (zoomed && !capturing)
          TextButton.icon(
            onPressed: onResetZoom,
            style: TextButton.styleFrom(foregroundColor: color),
            icon: const Icon(Icons.zoom_out_map_rounded, size: 18),
            label: const Text('Reset zoom'),
          ),
        if (showAllThresholds != null && !capturing)
          TextButton.icon(
            key: const Key('gems_trend_thresholds'),
            onPressed: onToggleThresholds,
            style: TextButton.styleFrom(foregroundColor: color),
            icon: Icon(
              showAllThresholds!
                  ? Icons.unfold_less_rounded
                  : Icons.unfold_more_rounded,
              size: 18,
            ),
            label: Text(showAllThresholds! ? 'Batas terdekat' : 'Semua batas'),
          ),
        if (canExport && !capturing)
          exporting
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                )
              : PopupMenuButton<_ExportKind>(
                  key: const Key('gems_trend_export'),
                  tooltip: 'Bagikan / ekspor',
                  icon: Icon(Icons.ios_share_rounded, color: color),
                  onSelected: onExport,
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: _ExportKind.image,
                      child: ListTile(
                        leading: Icon(Icons.image_outlined),
                        title: Text('Bagikan gambar grafik'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    PopupMenuItem(
                      value: _ExportKind.csv,
                      child: ListTile(
                        leading: Icon(Icons.table_chart_outlined),
                        title: Text('Ekspor data (CSV / Excel)'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
      ],
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.items});

  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox(width: 12),
        for (final (label, value) in items) ...[
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F7F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: Color(0xFF7B93A0),
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF10262E),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Keterangan ambang batas satu baris: AMAN 6–17,2 m · RAWAN ... (status
/// yang sedang berlaku ditebalkan).
class _ThresholdLegend extends StatelessWidget {
  const _ThresholdLegend({
    required this.config,
    required this.unit,
    required this.active,
  });

  final GemsStatusConfig config;
  final String unit;
  final GemsLevelStatus? active;

  String _num(double? v) => v == null ? '…' : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            const Text(
              'Ambang batas:',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF4C6470),
              ),
            ),
            for (final status in GemsLevelStatus.values)
              if (config.ranges[status] case final range?)
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: status == active
                        ? status.color.withValues(alpha: 0.16)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: status.color.withValues(
                        alpha: status == active ? 0.9 : 0.35,
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: status.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '${status.label} ${_num(range.min)}–${_num(range.max)} $unit',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: status == active
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: status == active
                              ? status.color
                              : const Color(0xFF4C6470),
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

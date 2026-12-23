import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../../data/elevation_service.dart';
import '../../shared/field_info.dart';
import 'op_fields.dart';
import 'operator_theme.dart';

/// Isian koordinat + tombol GPS gradient + preview mini map (flutter_map + OSM).
/// Menerima controller eksplisit agar bisa dipakai form intake maupun PAH.
class OpGpsField extends StatefulWidget {
  const OpGpsField({
    super.key,
    required this.latController,
    required this.lngController,
    this.elevController,
    this.elevRequired = false,
    required this.onChanged,
  });

  final TextEditingController latController;
  final TextEditingController lngController;
  final TextEditingController? elevController;
  final bool elevRequired;
  final VoidCallback onChanged;

  @override
  State<OpGpsField> createState() => _OpGpsFieldState();
}

class _OpGpsFieldState extends State<OpGpsField> {
  bool _loading = false;
  bool _loadingElevasi = false;
  final MapController _mapController = MapController();
  final _elevationService = ElevationService();

  @override
  void initState() {
    super.initState();
    widget.latController.addListener(_onCoordinateChanged);
    widget.lngController.addListener(_onCoordinateChanged);
  }

  @override
  void didUpdateWidget(covariant OpGpsField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.latController != widget.latController) {
      oldWidget.latController.removeListener(_onCoordinateChanged);
      widget.latController.addListener(_onCoordinateChanged);
    }
    if (oldWidget.lngController != widget.lngController) {
      oldWidget.lngController.removeListener(_onCoordinateChanged);
      widget.lngController.addListener(_onCoordinateChanged);
    }
  }

  @override
  void dispose() {
    widget.latController.removeListener(_onCoordinateChanged);
    widget.lngController.removeListener(_onCoordinateChanged);
    _mapController.dispose();
    super.dispose();
  }

  void _onCoordinateChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _ambilLokasi() async {
    setState(() => _loading = true);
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
          final pos = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              timeLimit: Duration(seconds: 12),
            ),
          );
          if (!mounted) return;
          widget.latController.text = pos.latitude.toStringAsFixed(6);
          widget.lngController.text = pos.longitude.toStringAsFixed(6);
          widget.onChanged();
          _mapController.move(LatLng(pos.latitude, pos.longitude), 15);
          // Lanjut otomatis: isi elevasi via layanan yang sama dengan peta.
          // Gagal = field tetap bisa diisi manual (lihat _ambilElevasi).
          _ambilElevasi(LatLng(pos.latitude, pos.longitude));
        }
      }
    } catch (_) {
      error = 'Tidak dapat mendeteksi lokasi saat ini.';
    }
    if (mounted) {
      setState(() => _loading = false);
      if (error != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error)));
      }
    }
  }

  /// Mengisi field elevasi otomatis via layanan elevasi (Open-Meteo dengan
  /// cadangan Open-Elevation). Berjalan terpisah agar lat/lng + peta langsung
  /// bisa dipakai; gagal = field tetap bisa diisi manual.
  Future<void> _ambilElevasi(LatLng point) async {
    final elevController = widget.elevController;
    if (elevController == null || !mounted) return;
    setState(() => _loadingElevasi = true);
    try {
      final elevasi = await _elevationService.fetchElevation(point);
      if (!mounted) return;
      elevController.text = elevasi.toStringAsFixed(1);
      widget.onChanged();
    } on ElevationException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${error.message} Silakan isi elevasi manual.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Elevasi otomatis gagal — silakan isi manual.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _loadingElevasi = false);
    }
  }

  Future<void> _hitungElevasiDariKoordinat() async {
    final lat = double.tryParse(widget.latController.text.trim());
    final lng = double.tryParse(widget.lngController.text.trim());
    if (lat == null || lng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Isi latitude dan longitude yang valid dulu.'),
        ),
      );
      return;
    }
    await _ambilElevasi(LatLng(lat, lng));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lat = double.tryParse(widget.latController.text);
    final lng = double.tryParse(widget.lngController.text);
    final hasPoint = lat != null && lng != null;
    final center = hasPoint ? LatLng(lat, lng) : const LatLng(-2.5, 118.0);
    final muted = theme.brightness == Brightness.dark
        ? OpDark.textMuted
        : const Color(0xFF7B93A0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: OpTextField(
                label: 'Latitude',
                controller: widget.latController,
                required: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                info: FieldInfo.latitude,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OpTextField(
                label: 'Longitude',
                controller: widget.lngController,
                required: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
              ),
            ),
          ],
        ),
        if (widget.elevController != null) ...[
          const SizedBox(height: 12),
          OpTextField(
            label: 'Elevasi (mdpl)',
            controller: widget.elevController,
            required: widget.elevRequired,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            hint: 'Otomatis setelah GPS / isi manual',
            suffix: _loadingElevasi
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    tooltip: 'Hitung elevasi dari koordinat',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 36,
                      height: 36,
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                    onPressed: hasPoint ? _hitungElevasiDariKoordinat : null,
                  ),
          ),
        ],
        if (_loadingElevasi)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Mengambil elevasi otomatis...',
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ),
        const SizedBox(height: 12),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [OpDark.gradientStart, OpDark.primaryDeep],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: OpDark.primary.withValues(alpha: 0.3),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _loading ? null : _ambilLokasi,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_loading)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    else
                      const Icon(
                        Icons.my_location_rounded,
                        size: 19,
                        color: Colors.white,
                      ),
                    const SizedBox(width: 10),
                    Text(
                      _loading
                          ? 'Mengambil lokasi...'
                          : 'Ambil Lokasi Saat Ini (GPS)',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: theme.brightness == Brightness.dark
                  ? OpDark.border
                  : const Color(0xFFE4EBEF),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: SizedBox(
              height: 180,
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: center,
                      initialZoom: hasPoint ? 15 : 5,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.siatab.siatab_mobile',
                      ),
                      if (hasPoint)
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: center,
                              width: 36,
                              height: 36,
                              alignment: Alignment.topCenter,
                              child: const Icon(
                                Icons.pin_drop_rounded,
                                color: OpDark.danger,
                                size: 36,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  if (hasPoint)
                    Positioned(
                      left: 10,
                      bottom: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (!hasPoint)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Isi latitude/longitude atau tekan tombol GPS untuk preview peta.',
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ),
      ],
    );
  }
}

/// Badge kesimpulan kondisi otomatis (hijau/amber/merah).
/// Netral terang/gelap — bisa dipakai form intake maupun PAH.
class KondisiSummaryCard extends StatelessWidget {
  const KondisiSummaryCard({super.key, required this.kesimpulan});

  final String kesimpulan;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (Color color, Color soft, IconData icon) = switch (kesimpulan) {
      'Berfungsi Baik' => (
        OpDark.success,
        dark ? OpDark.successSoft : const Color(0xFFE1F5E8),
        Icons.check_circle_rounded,
      ),
      String s when s.startsWith('Rusak Berat') => (
        OpDark.danger,
        dark ? OpDark.dangerSoft : const Color(0xFFFBE4E4),
        Icons.warning_rounded,
      ),
      'Belum dinilai' => (
        dark ? OpDark.textMuted : const Color(0xFF7B93A0),
        dark ? OpDark.cardAlt : const Color(0xFFEFF4F7),
        Icons.help_outline_rounded,
      ),
      _ => (
        OpDark.warn,
        dark ? OpDark.warnSoft : const Color(0xFFFBF0DA),
        Icons.build_rounded,
      ),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: soft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kesimpulan Kondisi (otomatis)',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? OpDark.textMuted
                        : const Color(0xFF7B93A0),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  kesimpulan,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../../data/elevation_service.dart';
import '../../../core/theme/app_theme.dart';

class CoordinateDetailSheet extends StatefulWidget {
  const CoordinateDetailSheet({super.key, required this.point});

  final LatLng point;

  @override
  State<CoordinateDetailSheet> createState() => _CoordinateDetailSheetState();
}

class _CoordinateDetailSheetState extends State<CoordinateDetailSheet> {
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.pin_drop_rounded,
                    color: AppColors.primary,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    'Titik Terpilih',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            CoordinateElevationCard(point: widget.point),
          ],
        ),
      ),
    );
  }
}

/// Kartu berisi koordinat titik dan elevasinya (diambil dari layanan
/// elevasi). Dipakai di sheet titik terpilih maupun sheet detail layer.
class CoordinateElevationCard extends StatefulWidget {
  const CoordinateElevationCard({super.key, required this.point});

  final LatLng point;

  @override
  State<CoordinateElevationCard> createState() =>
      _CoordinateElevationCardState();
}

class _CoordinateElevationCardState extends State<CoordinateElevationCard> {
  final _elevationService = ElevationService();
  late final Future<double> _elevation = _elevationService.fetchElevation(
    widget.point,
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InfoRow(
            label: 'Koordinat',
            value:
                '${widget.point.latitude.toStringAsFixed(6)}, '
                '${widget.point.longitude.toStringAsFixed(6)}',
          ),
          const Divider(height: 20),
          FutureBuilder<double>(
            future: _elevation,
            builder: (context, snapshot) {
              final String value;
              if (snapshot.connectionState != ConnectionState.done) {
                value = 'Memuat...';
              } else if (snapshot.hasError) {
                value = snapshot.error is ElevationException
                    ? (snapshot.error! as ElevationException).message
                    : 'Gagal memuat elevasi.';
              } else {
                value = '${snapshot.data!.toStringAsFixed(1)} mdpl';
              }
              return _InfoRow(label: 'Elevasi', value: value);
            },
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 2),
        Text(
          value,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: const Color(0xFF10262E),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

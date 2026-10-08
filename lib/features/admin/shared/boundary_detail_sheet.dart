import 'package:flutter/material.dart';

import '../../../models/map_boundary.dart';
import '../../../core/theme/app_theme.dart';

class BoundaryDetailSheet extends StatelessWidget {
  const BoundaryDetailSheet({super.key, required this.features});

  final List<MapBoundaryFeature> features;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < features.length; i++) ...[
              if (i > 0) const Divider(height: 32),
              _BoundarySection(feature: features[i]),
            ],
          ],
        ),
      ),
    );
  }
}

class _BoundarySection extends StatelessWidget {
  const _BoundarySection({required this.feature});

  final MapBoundaryFeature feature;

  @override
  Widget build(BuildContext context) {
    final layer = feature.layer;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: layer.borderColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                Icons.layers_rounded,
                color: layer.borderColor,
                size: 26,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    feature.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    layer.label,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
        if (feature.details.isNotEmpty) ...[
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                for (var i = 0; i < feature.details.length; i++) ...[
                  if (i > 0) const Divider(height: 20),
                  _InfoRow(
                    label: feature.details[i].$1,
                    value: feature.details[i].$2,
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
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

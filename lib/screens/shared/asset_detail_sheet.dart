import 'package:flutter/material.dart';

import '../../models/water_asset.dart';
import '../../theme/app_theme.dart';
import '../../widgets/status_pill.dart';

class AssetDetailSheet extends StatelessWidget {
  const AssetDetailSheet({super.key, required this.asset});

  final WaterAsset asset;

  bool get _isAktif => (asset.statusOperasi ?? '').toLowerCase() == 'operasi';

  @override
  Widget build(BuildContext context) {
    final categoryColor = asset.category.color;
    final categorySoft = asset.category.softColor;
    final statusColor = _isAktif ? AppColors.aktif : AppColors.tidakAktif;
    final statusSoft = _isAktif ? AppColors.aktifSoft : AppColors.tidakAktifSoft;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (asset.fotoUrl != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Image.network(
                    asset.fotoUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(color: AppColors.surfaceAlt),
                    loadingBuilder: (context, child, progress) =>
                        progress == null ? child : Container(color: AppColors.surfaceAlt),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(color: categorySoft, borderRadius: BorderRadius.circular(16)),
                  child: Icon(asset.category.icon, color: categoryColor, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(asset.name, style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          StatusPill(text: asset.category.label, color: categoryColor, softColor: categorySoft),
                          StatusPill(
                            text: asset.statusOperasi ?? 'Tidak diketahui',
                            color: statusColor,
                            softColor: statusSoft,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.surfaceAlt, borderRadius: BorderRadius.circular(16)),
              child: Column(
                children: [
                  _InfoRow(icon: Icons.place_rounded, label: 'Lokasi', value: asset.alamat),
                  if (asset.balai != null) ...[
                    const Divider(height: 20),
                    _InfoRow(icon: Icons.account_balance_rounded, label: 'Balai', value: asset.balai!),
                  ],
                  if (asset.debit != null) ...[
                    const Divider(height: 20),
                    _InfoRow(icon: Icons.water_outlined, label: 'Debit', value: '${asset.debit} L/detik'),
                  ],
                  if (asset.manfaatJiwa != null) ...[
                    const Divider(height: 20),
                    _InfoRow(icon: Icons.groups_rounded, label: 'Manfaat', value: '${asset.manfaatJiwa} jiwa'),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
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
          ),
        ),
      ],
    );
  }
}

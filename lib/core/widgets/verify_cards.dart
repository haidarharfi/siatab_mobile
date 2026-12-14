import 'package:flutter/material.dart';

import '../../models/water_asset.dart';
import '../theme/app_theme.dart';

/// Kartu metrik kecil (Total / Terverifikasi / dst.) — dipakai list
/// operator maupun Tab Data admin. Satu sumber, tampilan identik.
class OpMetricCard extends StatelessWidget {
  const OpMetricCard({
    super.key,
    required this.title,
    required this.value,
    required this.color,
    required this.soft,
  });

  final String title;
  final String value;
  final Color color;
  final Color soft;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 128,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: soft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: Color(0xFF7B93A0),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// Chip filter pil (radius 12, selected = primary) — list operator & admin.
class OpFilterChip extends StatelessWidget {
  const OpFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary : const Color(0xFFE4EBEF),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : const Color(0xFF4C6470),
          ),
        ),
      ),
    );
  }
}

/// Kartu item aset ala operator: ikon kategori, kode integrasi, nama,
/// nama sistem, kode sumur, lokasi, badge verifikasi + chip fungsi +
/// chip "Catatan Verifikasi (n)". Dipakai list operator & Tab Data admin.
class AssetVerifyCard extends StatelessWidget {
  const AssetVerifyCard({super.key, required this.asset, required this.onTap});

  final WaterAsset asset;
  final VoidCallback onTap;

  (Color, Color) get _verifyColors => switch (asset.verifyKind) {
    VerifyKind.verified => (AppColors.aktif, AppColors.aktifSoft),
    VerifyKind.reverify => (const Color(0xFFEF6C00), const Color(0xFFFBEEDF)),
    VerifyKind.unverified => (const Color(0xFF7B93A0), AppColors.surfaceAlt),
  };

  @override
  Widget build(BuildContext context) {
    final (vColor, vSoft) = _verifyColors;
    final color = asset.category.color;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE4EBEF)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: asset.category.softColor,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(asset.category.icon, color: color, size: 21),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if ((asset.kodeIntegrasi ?? '').isNotEmpty)
                          Text(
                            asset.kodeIntegrasi!,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF7B93A0),
                            ),
                          ),
                        Text(
                          asset.name,
                          style: Theme.of(
                            context,
                          ).textTheme.titleMedium?.copyWith(fontSize: 15),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if ((asset.namaSistem ?? '').isNotEmpty)
                          Text(
                            asset.namaSistem!,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF4C6470),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        if ((asset.kodeSumur ?? '').isNotEmpty)
                          Text(
                            'Kode Sumur: ${asset.kodeSumur!}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF4C6470),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  if (asset.verifyNoteCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFBEEDF),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.comment_outlined,
                            size: 13,
                            color: Color(0xFFEF6C00),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Catatan Verifikasi (${asset.verifyNoteCount})',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFEF6C00),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                [
                  asset.balai,
                  asset.kota,
                  asset.provinsi,
                  asset.namaCat,
                ].where((p) => p != null && p.isNotEmpty).join(' • '),
                style: Theme.of(context).textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: vSoft,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      asset.verifyKind.label,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: vColor,
                      ),
                    ),
                  ),
                  if ((asset.fungsiSumur ?? '').isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: asset.category.softColor,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        asset.fungsiSumur!,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

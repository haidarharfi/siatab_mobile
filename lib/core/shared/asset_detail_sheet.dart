import 'package:flutter/material.dart';

import '../../../models/balai_summary.dart';
import '../../../models/water_asset.dart';
import '../theme/app_theme.dart';
import '../utils/number_formatters.dart';
import '../widgets/status_pill.dart';

class AssetDetailSheet extends StatefulWidget {
  const AssetDetailSheet({
    super.key,
    required this.asset,
    this.distanceMeters,
    this.onNavigate,
    this.expandedInitially = true,
  });

  final WaterAsset asset;
  final double? distanceMeters;
  final VoidCallback? onNavigate;
  final bool expandedInitially;

  @override
  State<AssetDetailSheet> createState() => _AssetDetailSheetState();
}

class _AssetDetailSheetState extends State<AssetDetailSheet> {
  late bool _showFullDetails = widget.expandedInitially;

  @override
  Widget build(BuildContext context) {
    final asset = widget.asset;
    final categoryColor = asset.category.color;
    final categorySoft = asset.category.softColor;
    final group = BalaiSummary.classifyOperational(asset.statusOperasi);
    final (statusColor, statusSoft) = switch (group) {
      OperationalGroup.aktif => (AppColors.aktif, AppColors.aktifSoft),
      OperationalGroup.belumAktif => (
        AppColors.warning,
        AppColors.warningSoft,
      ),
    };
    final (vColor, vSoft) = switch (asset.verifyKind) {
      VerifyKind.verified => (AppColors.aktif, AppColors.aktifSoft),
      VerifyKind.reverify => (AppColors.warning, AppColors.warningSoft),
      VerifyKind.unverified => (AppColors.textMuted, AppColors.surfaceAlt),
    };

    final code = (asset.kodeSumur ?? '').trim().isNotEmpty
        ? asset.kodeSumur!.trim()
        : (asset.kodeIntegrasi ?? '').trim();
    final debitValue = asset.debitPompa ?? asset.debit;
    final luasLayanan = asset.luasLayananSaatIni ?? asset.luasLayananAwal;

    final thirdMetricLabel = luasLayanan != null ? 'Luas Layanan' : 'Manfaat';
    final thirdMetricValue = luasLayanan != null
        ? '${NumberFormatters.formatDecimal(luasLayanan)} Ha'
        : asset.manfaatJiwa != null
        ? '${NumberFormatters.formatInt(asset.manfaatJiwa!)} jiwa'
        : '-';

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: categorySoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    asset.category.icon,
                    color: categoryColor,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          StatusPill(
                            text: asset.category.label,
                            color: categoryColor,
                            softColor: categorySoft,
                          ),
                          StatusPill(
                            text: group.label,
                            color: statusColor,
                            softColor: statusSoft,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        asset.name,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (code.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Kode: $code',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted,
                            fontFeatures: NumberFormatters.tabularFeatures,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _CompactMetricTile(
                    icon: Icons.near_me_rounded,
                    label: 'Jarak',
                    value: widget.distanceMeters != null
                        ? NumberFormatters.formatDistance(
                            widget.distanceMeters!,
                          )
                        : '-',
                    accentColor: AppColors.accentBlue,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _CompactMetricTile(
                    icon: Icons.water_outlined,
                    label: 'Debit',
                    value: debitValue != null
                        ? '${NumberFormatters.formatDecimal(debitValue)} L/dtk'
                        : '-',
                    accentColor: categoryColor,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _CompactMetricTile(
                    icon: luasLayanan != null
                        ? Icons.crop_free_rounded
                        : Icons.groups_rounded,
                    label: thirdMetricLabel,
                    value: thirdMetricValue,
                    accentColor: AppColors.primary,
                  ),
                ),
              ],
            ),
            if (widget.onNavigate != null) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onNavigate!();
                      },
                      icon: const Icon(Icons.navigation_rounded, size: 18),
                      label: const Text('Rute'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          setState(() => _showFullDetails = !_showFullDetails),
                      icon: Icon(
                        _showFullDetails
                            ? Icons.expand_less_rounded
                            : Icons.info_outline_rounded,
                        size: 18,
                      ),
                      label: const Text('Detail'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        backgroundColor: AppColors.surface,
                        side: const BorderSide(
                          color: AppColors.cardBorder,
                          width: 1.2,
                        ),
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 220),
              crossFadeState: _showFullDetails
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              firstChild: const SizedBox.shrink(),
              secondChild: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),
                  if (asset.fotoUrl != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Image.network(
                          asset.fotoUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              Container(color: AppColors.surfaceAlt),
                          loadingBuilder: (context, child, progress) =>
                              progress == null
                              ? child
                              : Container(color: AppColors.surfaceAlt),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      StatusPill(
                        text: asset.verifyKind.label,
                        color: vColor,
                        softColor: vSoft,
                      ),
                      if (asset.verifyNoteCount > 0)
                        StatusPill(
                          text:
                              'Catatan Verifikasi (${asset.verifyNoteCount})',
                          color: AppColors.warning,
                          softColor: AppColors.warningSoft,
                        ),
                      if ((asset.fungsiSumur ?? '').trim().isNotEmpty)
                        StatusPill(
                          text: asset.fungsiSumur!.trim(),
                          color: categoryColor,
                          softColor: categorySoft,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Column(
                      children: [
                        _InfoRow(
                          icon: Icons.place_rounded,
                          label: 'Lokasi',
                          value: asset.alamat,
                        ),
                        if ((asset.namaSistem ?? '').isNotEmpty) ...[
                          const Divider(height: 20),
                          _InfoRow(
                            icon: Icons.hub_outlined,
                            label: 'Nama Sistem',
                            value: asset.namaSistem!,
                          ),
                        ],
                        if (asset.balai != null) ...[
                          const Divider(height: 20),
                          _InfoRow(
                            icon: Icons.account_balance_rounded,
                            label: 'Balai',
                            value: asset.balai!,
                          ),
                        ],
                        if (asset.hasValidCoordinates) ...[
                          const Divider(height: 20),
                          _InfoRow(
                            icon: Icons.my_location_rounded,
                            label: 'Koordinat',
                            value:
                                '${asset.lat.toStringAsFixed(5)}, ${asset.lng.toStringAsFixed(5)}',
                          ),
                        ],
                      ],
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

class _CompactMetricTile extends StatelessWidget {
  const _CompactMetricTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.accentColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: accentColor),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                fontFeatures: NumberFormatters.tabularFeatures,
              ),
            ),
          ),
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
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontFeatures: NumberFormatters.tabularFeatures,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

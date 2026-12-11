import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/water_asset_repository.dart';
import '../theme/app_theme.dart';
import '../utils/number_formatters.dart';

/// Compact header status pill showing local SQLite cache freshness and a
/// manual sync button so 10,000+ records are only fetched when requested.
class SyncStatusPill extends StatelessWidget {
  const SyncStatusPill({super.key, this.compact = false});

  final bool compact;

  String _formatUpdatedAge(DateTime? updatedAt) {
    if (updatedAt == null) return 'Siap digunakan';
    final diff = DateTime.now().difference(updatedAt);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return 'Diperbarui ${diff.inMinutes} mnt lalu';
    if (diff.inHours < 24) return 'Diperbarui ${diff.inHours} jam lalu';
    return 'Diperbarui ${diff.inDays} hari lalu';
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<WaterAssetRepository>();
    final syncing = repo.isSyncing;
    final hasData = repo.hasLocalCache;
    final total = repo.allAssets.length;

    final statusText = syncing
        ? 'Menyinkronkan data...'
        : !hasData
        ? 'Belum ada cache lokal'
        : 'Data Tersimpan Lokal • ${_formatUpdatedAge(repo.lastCacheUpdate)}';

    final accent = syncing
        ? AppColors.accentBlue
        : repo.isOffline
        ? AppColors.warning
        : AppColors.aktif;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 6 : 7,
      ),
      decoration: AppDecorations.card(
        radius: 12,
        borderColor: AppColors.cardBorder,
        boxShadow: compact ? AppShadows.floating : AppShadows.card,
      ),
      child: Row(
        children: [
          if (syncing)
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: accent),
            )
          else
            Icon(
              repo.isOffline
                  ? Icons.cloud_off_rounded
                  : Icons.cloud_done_rounded,
              size: 15,
              color: accent,
            ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              compact && hasData && !syncing
                  ? '$statusText (${NumberFormatters.formatInt(total)})'
                  : statusText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
                fontFeatures: NumberFormatters.tabularFeatures,
              ),
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: syncing ? null : () => repo.refresh(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.accentBlueSoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.sync_rounded,
                    size: 13.5,
                    color: syncing ? AppColors.textMuted : AppColors.accentBlue,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    syncing ? 'Sync...' : 'Sync',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: syncing
                          ? AppColors.textMuted
                          : AppColors.accentBlue,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

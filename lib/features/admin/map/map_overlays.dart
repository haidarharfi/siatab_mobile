import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/number_formatters.dart';
import '../../../models/balai_summary.dart';
import '../../../models/water_asset.dart';
import 'map_geo_service.dart';

/// Sleek floating pill button to trigger user-centered Nearby Infrastructure search.
class FindNearbyFloatingPill extends StatelessWidget {
  const FindNearbyFloatingPill({
    super.key,
    required this.onTap,
    this.loading = false,
  });

  final VoidCallback onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      borderRadius: BorderRadius.circular(24),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: loading ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: AppShadows.floating,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              else
                const Icon(
                  Icons.radar_rounded,
                  size: 17,
                  color: Colors.white,
                ),
              const SizedBox(width: 7),
              const Text(
                'Cari Terdekat',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Floating top bar during user-centered Nearby Radius mode (`1 km`, `3 km`, `5 km`, `10 km`).
class NearbyRadiusBar extends StatelessWidget {
  const NearbyRadiusBar({
    super.key,
    required this.radiusKm,
    required this.matchCount,
    required this.onRadiusChanged,
    required this.onClose,
  });

  final double radiusKm;
  final int matchCount;
  final ValueChanged<double> onRadiusChanged;
  final VoidCallback onClose;

  static const _options = [1.0, 3.0, 5.0, 10.0];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: AppDecorations.card(
        radius: 16,
        borderColor: AppColors.accentBlue.withValues(alpha: 0.35),
        boxShadow: AppShadows.floating,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.accentBlueSoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.radar_rounded,
                  size: 17,
                  color: AppColors.accentBlue,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Infrastruktur Terdekat',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      '${NumberFormatters.formatInt(matchCount)} aset dalam radius ${radiusKm.toInt()} km dari lokasi Anda',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted,
                        fontFeatures: NumberFormatters.tabularFeatures,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onClose,
                tooltip: 'Tutup radius terdekat',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.close_rounded,
                  size: 19,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                const Text(
                  'Radius:',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(width: 8),
                for (final km in _options) ...[
                  _RadiusChip(
                    label: '${km.toInt()} km',
                    selected: radiusKm == km,
                    onTap: () => onRadiusChanged(km),
                  ),
                  if (km != _options.last) const SizedBox(width: 6),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RadiusChip extends StatelessWidget {
  const _RadiusChip({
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
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.accentBlue : AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.accentBlue : AppColors.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textSecondary,
            fontFeatures: NumberFormatters.tabularFeatures,
          ),
        ),
      ),
    );
  }
}

/// Horizontal scrollable list of nearby assets sorted by distance.
class NearbyAssetsCarousel extends StatelessWidget {
  const NearbyAssetsCarousel({
    super.key,
    required this.matches,
    required this.radiusKm,
    required this.onSelect,
  });

  final List<NearbyAssetMatch> matches;
  final double radiusKm;
  final ValueChanged<WaterAsset> onSelect;

  @override
  Widget build(BuildContext context) {
    if (matches.isEmpty) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: AppDecorations.card(
          radius: 16,
          boxShadow: AppShadows.floating,
        ),
        child: Row(
          children: [
            const Icon(
              Icons.location_searching_rounded,
              size: 18,
              color: AppColors.textMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Tidak ada infrastruktur lain dalam radius ${radiusKm.toInt()} km. Coba perluas ke 5 km atau 10 km.',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      height: 110,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: matches.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final match = matches[index];
          final asset = match.asset;
          final distText = NumberFormatters.formatDistance(
            match.distanceMeters,
          );
          final debit = asset.debitPompa ?? asset.debit;
          final group = BalaiSummary.classifyOperational(asset.statusOperasi);

          return Container(
            width: 256,
            decoration: AppDecorations.card(
              radius: 16,
              boxShadow: AppShadows.floating,
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => onSelect(asset),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: asset.category.softColor,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              asset.category.icon,
                              size: 18,
                              color: asset.category.color,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${asset.name} • $distText dari lokasi Anda',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                                fontFeatures: NumberFormatters.tabularFeatures,
                                height: 1.25,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: asset.category.softColor,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              asset.category.label,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: asset.category.color,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              debit != null
                                  ? '${NumberFormatters.formatDecimal(debit)} L/dtk • ${group.label}'
                                  : group.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textMuted,
                                fontFeatures: NumberFormatters.tabularFeatures,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Top turn-by-turn guidance banner shown while simulated/active navigation runs.
class TurnByTurnBanner extends StatelessWidget {
  const TurnByTurnBanner({
    super.key,
    required this.steps,
    required this.currentIndex,
    required this.autoPlaying,
    required this.onPrev,
    required this.onNext,
    required this.onToggleAuto,
    required this.onStop,
  });

  final List<RouteStep> steps;
  final int currentIndex;
  final bool autoPlaying;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onToggleAuto;
  final VoidCallback onStop;

  IconData _iconFor(String maneuver) => switch (maneuver) {
    'turn-left' => Icons.turn_left_rounded,
    'turn-right' => Icons.turn_right_rounded,
    'arrive' => Icons.flag_rounded,
    'depart' => Icons.navigation_rounded,
    _ => Icons.straight_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final step = steps[currentIndex.clamp(0, steps.length - 1)];
    final isLast = currentIndex >= steps.length - 1;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppShadows.floating,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  _iconFor(step.maneuverType),
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      step.instruction,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      step.distanceMeters > 0
                          ? '${NumberFormatters.formatDistance(step.distanceMeters)} • Langkah ${currentIndex + 1}/${steps.length}'
                          : 'Tujuan tercapai • Langkah ${currentIndex + 1}/${steps.length}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.8),
                        fontFeatures: NumberFormatters.tabularFeatures,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onStop,
                tooltip: 'Akhiri navigasi',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _BannerActionButton(
                icon: Icons.chevron_left_rounded,
                label: 'Sebelumnya',
                onTap: currentIndex > 0 ? onPrev : null,
              ),
              const SizedBox(width: 8),
              _BannerActionButton(
                icon: autoPlaying
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
                label: autoPlaying ? 'Jeda' : 'Simulasi',
                onTap: onToggleAuto,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _BannerActionButton(
                  icon: isLast ? Icons.check_rounded : Icons.chevron_right_rounded,
                  label: isLast ? 'Selesai' : 'Berikutnya',
                  highlighted: true,
                  onTap: isLast ? onStop : onNext,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BannerActionButton extends StatelessWidget {
  const _BannerActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: highlighted
          ? AppColors.accentBlue
          : Colors.white.withValues(alpha: enabled ? 0.14 : 0.06),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: Colors.white.withValues(alpha: enabled ? 1 : 0.4),
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white.withValues(alpha: enabled ? 1 : 0.4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Floating bottom route summary pill with ETA, distance, Mulai Navigasi,
/// and external Google Maps deep-link button.
class RouteSummaryCard extends StatelessWidget {
  const RouteSummaryCard({
    super.key,
    required this.destination,
    required this.route,
    required this.loading,
    required this.navigating,
    required this.onStartNavigation,
    required this.onOpenExternalMaps,
    required this.onClose,
  });

  final WaterAsset destination;
  final RouteResult? route;
  final bool loading;
  final bool navigating;
  final VoidCallback onStartNavigation;
  final VoidCallback onOpenExternalMaps;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final etaText = route == null ? '-' : '${route!.durationMinutes} menit';
    final distText = route == null
        ? '-'
        : '${NumberFormatters.formatOneDecimal(route!.distanceKm)} km';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppDecorations.card(
        radius: 18,
        borderColor: AppColors.accentBlue.withValues(alpha: 0.35),
        boxShadow: AppShadows.floating,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: destination.category.softColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  destination.category.icon,
                  color: destination.category.color,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      destination.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    if (loading)
                      const Text(
                        'Menghitung rute terbaik...',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.accentBlue,
                        ),
                      )
                    else
                      Row(
                        children: [
                          Text(
                            etaText,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.aktif,
                              fontFeatures: NumberFormatters.tabularFeatures,
                            ),
                          ),
                          const Text(
                            ' • ',
                            style: TextStyle(color: AppColors.textMuted),
                          ),
                          Text(
                            distText,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                              fontFeatures: NumberFormatters.tabularFeatures,
                            ),
                          ),
                          if (route?.isSimulated == true) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceAlt,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'Estimasi',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onClose,
                tooltip: 'Tutup rute',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.close_rounded,
                  size: 19,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: loading || route == null
                      ? null
                      : onStartNavigation,
                  icon: Icon(
                    navigating
                        ? Icons.stop_circle_outlined
                        : Icons.navigation_rounded,
                    size: 18,
                  ),
                  label: Text(navigating ? 'Hentikan' : 'Mulai Navigasi'),
                  style: FilledButton.styleFrom(
                    backgroundColor: navigating
                        ? AppColors.tidakAktif
                        : AppColors.accentBlue,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: onOpenExternalMaps,
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('Google Maps'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.cardBorder),
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/gems_api_client.dart';
import '../../../data/gems_daily_status_service.dart';
import '../../../data/gems_favorites_store.dart';
import '../../../models/gems.dart';
import 'gems_device_sheet.dart';

enum _SummaryFilter {
  all,
  favorites,
  rusak,
  kritis,
  rawan,
  aman,
  noStatus,
  notUpdating,
}

/// Ringkasan status AGLR harian (nilai jam 00.00 terakhir) semua alat GeMS.
class GemsStatusSummaryScreen extends StatefulWidget {
  const GemsStatusSummaryScreen({super.key, this.initialFavoritesOnly = false});

  final bool initialFavoritesOnly;

  @override
  State<GemsStatusSummaryScreen> createState() =>
      _GemsStatusSummaryScreenState();
}

class _GemsStatusSummaryScreenState extends State<GemsStatusSummaryScreen> {
  static final _dayFormat = DateFormat('dd MMM yyyy');
  static final _timeFormat = DateFormat('dd MMM yyyy HH:mm');

  late _SummaryFilter _filter = widget.initialFavoritesOnly
      ? _SummaryFilter.favorites
      : _SummaryFilter.all;
  String _query = '';
  String? _balai;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _refresh();
    });
  }

  Future<void> _refresh({bool force = false}) {
    return context.read<GemsDailyStatusService>().refresh(
      force: force,
      priority: context.read<GemsFavoritesStore>().kodes,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesFilter(
    GemsDailyStatus item,
    _SummaryFilter filter,
    GemsFavoritesStore favorites,
    DateTime reference,
  ) {
    return switch (filter) {
      _SummaryFilter.all => true,
      _SummaryFilter.favorites => favorites.contains(item.well.kodeIntegrasi),
      _SummaryFilter.rusak => item.status == GemsLevelStatus.rusak,
      _SummaryFilter.kritis => item.status == GemsLevelStatus.kritis,
      _SummaryFilter.rawan => item.status == GemsLevelStatus.rawan,
      _SummaryFilter.aman => item.status == GemsLevelStatus.aman,
      _SummaryFilter.noStatus => item.status == null,
      _SummaryFilter.notUpdating => gemsNotUpdating(
        item.well.aglrTimestamp,
        reference,
      ),
    };
  }

  bool _matchesQuery(GemsDailyStatus item) {
    if (_balai != null && item.well.balai != _balai) return false;
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return true;
    final haystack = [
      item.well.name,
      item.well.kodeIntegrasi,
      item.well.balai ?? '',
    ].join(' ').toLowerCase();
    return query
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .every(haystack.contains);
  }

  void _setFilter(_SummaryFilter filter) {
    setState(() => _filter = _filter == filter ? _SummaryFilter.all : filter);
  }

  void _openDevice(GemsWell well, DateTime reference) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => GemsDeviceSheet(
        well: well,
        client: context.read<GemsApiClient>(),
        referenceTime: reference,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = context.watch<GemsDailyStatusService>();
    final favorites = context.watch<GemsFavoritesStore>();
    final reference = service.snapshot?.referenceTime ?? DateTime.now();
    final all = service.results.toList();

    int count(_SummaryFilter filter) => all
        .where(
          (item) =>
              _matchesQuery(item) &&
              _matchesFilter(item, filter, favorites, reference),
        )
        .length;

    final visible =
        all
            .where(
              (item) =>
                  _matchesQuery(item) &&
                  _matchesFilter(item, _filter, favorites, reference),
            )
            .toList()
          ..sort((a, b) {
            final fa = favorites.contains(a.well.kodeIntegrasi) ? 0 : 1;
            final fb = favorites.contains(b.well.kodeIntegrasi) ? 0 : 1;
            if (fa != fb) return fa - fb;
            final rank = a.severityRank.compareTo(b.severityRank);
            if (rank != 0) return rank;
            return a.well.name.toLowerCase().compareTo(
              b.well.name.toLowerCase(),
            );
          });

    final balaiOptions =
        all
            .map((item) => item.well.balai)
            .whereType<String>()
            .where((value) => value.trim().isNotEmpty)
            .toSet()
            .toList()
          ..sort();

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        titleSpacing: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Status AGLR Harian',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            Text(
              'Dari nilai jam 00.00 terakhir, sama dengan website',
              style: TextStyle(fontSize: 11, color: Color(0xFF7B93A0)),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('gems_summary_refresh'),
            tooltip: 'Periksa ulang semua alat',
            onPressed: service.running ? null : () => _refresh(force: true),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _refresh(force: true),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              sliver: SliverList.list(
                children: [
                  if (service.running)
                    _ProgressCard(done: service.done, total: service.total)
                  else if (service.error != null)
                    _MessageCard(
                      icon: Icons.cloud_off_rounded,
                      color: AppColors.tidakAktif,
                      message: service.error!,
                      actionLabel: 'Coba lagi',
                      onAction: () => _refresh(force: true),
                    )
                  else if (service.failedCount > 0)
                    _MessageCard(
                      icon: Icons.sync_problem_rounded,
                      color: GemsLiveState.stale.color,
                      message:
                          '${service.failedCount} alat gagal diperiksa '
                          '(server sibuk). Ketuk Coba lagi untuk '
                          'memeriksa ulang alat tersebut saja.',
                      actionLabel: 'Coba lagi',
                      onAction: _refresh,
                    )
                  else if (service.checkedAt != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Diperiksa ${_timeFormat.format(service.checkedAt!)}'
                        ' • ${all.length} alat AGLR',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      for (final status in const [
                        GemsLevelStatus.rusak,
                        GemsLevelStatus.kritis,
                        GemsLevelStatus.rawan,
                        GemsLevelStatus.aman,
                      ]) ...[
                        if (status != GemsLevelStatus.rusak)
                          const SizedBox(width: 8),
                        Expanded(
                          child: _StatusTile(
                            key: Key('gems_summary_tile_${status.key}'),
                            label: status.label,
                            count: count(_filterFor(status)),
                            color: status.color,
                            softColor: status.softColor,
                            selected: _filter == _filterFor(status),
                            onTap: () => _setFilter(_filterFor(status)),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _FilterChip(
                          key: const Key('gems_summary_filter_all'),
                          label: 'Semua',
                          count: count(_SummaryFilter.all),
                          selected: _filter == _SummaryFilter.all,
                          onTap: () =>
                              setState(() => _filter = _SummaryFilter.all),
                        ),
                        _FilterChip(
                          key: const Key('gems_summary_filter_favorites'),
                          label: 'Dipantau',
                          icon: Icons.star_rounded,
                          iconColor: const Color(0xFFF5B301),
                          count: count(_SummaryFilter.favorites),
                          selected: _filter == _SummaryFilter.favorites,
                          onTap: () => _setFilter(_SummaryFilter.favorites),
                        ),
                        _FilterChip(
                          key: const Key('gems_summary_filter_not_updating'),
                          label: 'Tidak update',
                          icon: Icons.portable_wifi_off_rounded,
                          iconColor: GemsLiveState.stale.color,
                          count: count(_SummaryFilter.notUpdating),
                          selected: _filter == _SummaryFilter.notUpdating,
                          onTap: () => _setFilter(_SummaryFilter.notUpdating),
                        ),
                        _FilterChip(
                          label: 'Belum ada status',
                          icon: Icons.help_outline_rounded,
                          iconColor: AppColors.textMuted,
                          count: count(_SummaryFilter.noStatus),
                          selected: _filter == _SummaryFilter.noStatus,
                          onTap: () => _setFilter(_SummaryFilter.noStatus),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 42,
                          child: TextField(
                            key: const Key('gems_summary_search'),
                            controller: _searchController,
                            onChanged: (value) =>
                                setState(() => _query = value),
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: 'Cari nama atau kode alat',
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                size: 20,
                              ),
                              suffixIcon: _query.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Hapus',
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _query = '');
                                      },
                                    ),
                              isDense: true,
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: EdgeInsets.zero,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: AppColors.cardBorder,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: AppColors.cardBorder,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _BalaiButton(
                        options: balaiOptions,
                        selected: _balai,
                        onSelected: (value) => setState(() => _balai = value),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
            if (visible.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 48),
                  child: Text(
                    service.running && all.isEmpty
                        ? 'Sedang memeriksa alat...'
                        : _filter == _SummaryFilter.favorites &&
                              favorites.count == 0
                        ? 'Belum ada alat yang dipantau.\nBuka detail alat lalu '
                              'ketuk ikon bintang untuk memantaunya.'
                        : 'Tidak ada alat yang cocok.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textMuted),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: SliverList.separated(
                  itemCount: visible.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = visible[index];
                    return _StatusRow(
                      key: ValueKey('gems_status_${item.well.kodeIntegrasi}'),
                      item: item,
                      reference: reference,
                      favorite: favorites.contains(item.well.kodeIntegrasi),
                      dayFormat: _dayFormat,
                      timeFormat: _timeFormat,
                      onToggleFavorite: () =>
                          favorites.toggle(item.well.kodeIntegrasi),
                      onTap: () => _openDevice(item.well, reference),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  static _SummaryFilter _filterFor(GemsLevelStatus status) => switch (status) {
    GemsLevelStatus.rusak => _SummaryFilter.rusak,
    GemsLevelStatus.kritis => _SummaryFilter.kritis,
    GemsLevelStatus.rawan => _SummaryFilter.rawan,
    GemsLevelStatus.aman => _SummaryFilter.aman,
  };
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final value = total == 0 ? null : done / total;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            total == 0
                ? 'Memuat daftar alat GeMS...'
                : 'Memeriksa nilai jam 00.00 • $done dari $total alat',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: value, minHeight: 6),
          ),
        ],
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.icon,
    required this.color,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final Color color;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 12.5, color: color),
            ),
          ),
          if (actionLabel != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}

class _StatusTile extends StatelessWidget {
  const _StatusTile({
    super.key,
    required this.label,
    required this.count,
    required this.color,
    required this.softColor,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final Color color;
  final Color softColor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? color : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? color : color.withValues(alpha: 0.35),
              width: 1.4,
            ),
          ),
          child: Column(
            children: [
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                  color: selected ? Colors.white : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.icon,
    this.iconColor,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Material(
        color: selected ? AppColors.primary : Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.cardBorder,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 15,
                    color: selected ? Colors.white : iconColor ?? fg,
                  ),
                  const SizedBox(width: 4),
                ],
                Text(
                  '$label ($count)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BalaiButton extends StatelessWidget {
  const _BalaiButton({
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final List<String> options;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final active = selected != null;
    return PopupMenuButton<String>(
      key: const Key('gems_summary_balai'),
      tooltip: 'Filter balai',
      enabled: options.isNotEmpty,
      onSelected: (value) => onSelected(value.isEmpty ? null : value),
      itemBuilder: (_) => [
        const PopupMenuItem(value: '', child: Text('Semua balai')),
        for (final option in options)
          PopupMenuItem(
            value: option,
            child: Text(
              option,
              style: TextStyle(
                fontWeight: option == selected
                    ? FontWeight.w700
                    : FontWeight.w400,
              ),
            ),
          ),
      ],
      child: Container(
        height: 42,
        constraints: const BoxConstraints(maxWidth: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: active ? AppColors.primarySoft : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? AppColors.primary : AppColors.cardBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.apartment_rounded,
              size: 18,
              color: active ? AppColors.primary : AppColors.textMuted,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                selected ?? 'Balai',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: active ? AppColors.primary : AppColors.textSecondary,
                ),
              ),
            ),
            const Icon(Icons.arrow_drop_down_rounded, size: 20),
          ],
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    super.key,
    required this.item,
    required this.reference,
    required this.favorite,
    required this.dayFormat,
    required this.timeFormat,
    required this.onToggleFavorite,
    required this.onTap,
  });

  final GemsDailyStatus item;
  final DateTime reference;
  final bool favorite;
  final DateFormat dayFormat;
  final DateFormat timeFormat;
  final VoidCallback onToggleFavorite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = item.status;
    final daily = item.lastDaily;
    final well = item.well;
    final color = status?.color ?? AppColors.textMuted;
    final notUpdating = gemsNotUpdating(well.aglrTimestamp, reference);
    final last = well.aglrTimestamp;

    final String detailLine;
    if (item.error != null) {
      detailLine = 'Gagal diperiksa: ${item.error}';
    } else if (daily == null) {
      detailLine = 'Belum ada data harian jam 00.00';
    } else {
      detailLine =
          '00.00 • ${dayFormat.format(daily.day)} • '
          '${daily.value.toStringAsFixed(2)} m';
    }

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 5,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(14),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          well.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            well.balai,
                            well.kodeIntegrasi,
                          ].whereType<String>().join(' • '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          detailLine,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: item.error != null
                                ? AppColors.tidakAktif
                                : AppColors.textSecondary,
                          ),
                        ),
                        if (status == null &&
                            item.error == null &&
                            daily != null &&
                            item.config == null) ...[
                          const SizedBox(height: 2),
                          const Text(
                            'Batas status belum diisi di server',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                        if (notUpdating) ...[
                          const SizedBox(height: 6),
                          _NotUpdatingTag(
                            text: last == null
                                ? 'Belum pernah mengirim data'
                                : 'Tidak update ${gemsAgeLabel(reference.difference(last))}'
                                      ' • terakhir ${timeFormat.format(last)}',
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 6, 4, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      IconButton(
                        tooltip: favorite
                            ? 'Berhenti memantau'
                            : 'Pantau alat ini',
                        visualDensity: VisualDensity.compact,
                        onPressed: onToggleFavorite,
                        icon: Icon(
                          favorite
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: favorite
                              ? const Color(0xFFF5B301)
                              : AppColors.textMuted,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: status != null
                            ? StatusPill(
                                text: status.label,
                                color: status.color,
                                softColor: status.softColor,
                              )
                            : const StatusPill(
                                text: '—',
                                color: AppColors.textMuted,
                                softColor: AppColors.surfaceAlt,
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NotUpdatingTag extends StatelessWidget {
  const _NotUpdatingTag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final color = GemsLiveState.stale.color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: GemsLiveState.stale.softColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.portable_wifi_off_rounded, size: 13, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

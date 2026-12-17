import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/shared/asset_detail_sheet.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/number_formatters.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../data/water_asset_repository.dart';
import '../../../models/balai_summary.dart';
import '../../../models/water_asset.dart';
import '../../shell/shell_controller.dart';

class BalaiDetailScreen extends StatefulWidget {
  const BalaiDetailScreen({super.key, required this.balaiName});

  final String balaiName;

  @override
  State<BalaiDetailScreen> createState() => _BalaiDetailScreenState();
}

class _BalaiDetailScreenState extends State<BalaiDetailScreen> {
  static const _assetPageChunk = 30;

  final ScrollController _scrollController = ScrollController();
  final Set<AssetCategory> _selectedCategories = {};
  int _visibleAssetLimit = _assetPageChunk;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 280) {
      setState(() => _visibleAssetLimit += _assetPageChunk);
    }
  }

  void _toggleCategory(AssetCategory category) {
    setState(() {
      if (!_selectedCategories.remove(category)) {
        _selectedCategories.add(category);
      }
      _visibleAssetLimit = _assetPageChunk;
    });
  }

  @override
  Widget build(BuildContext context) {
    final repository = context.watch<WaterAssetRepository>();
    final assets = repository.allAssets
        .where((asset) => BalaiSummary.balaiNameOf(asset) == widget.balaiName)
        .toList();
    final summaries = BalaiSummary.fromAssets(assets);
    final summary = summaries.isEmpty ? null : summaries.first;

    final filteredAssets = _selectedCategories.isEmpty
        ? assets
        : assets
              .where((asset) => _selectedCategories.contains(asset.category))
              .toList();
    final activeSummaries = BalaiSummary.fromAssets(filteredAssets);
    final activeSummary = activeSummaries.isEmpty
        ? summary
        : activeSummaries.first;

    final availableCategories = summary == null
        ? const <AssetCategory>[]
        : AssetCategory.values
              .where((category) => summary.countOf(category) > 0)
              .toList();
    final detailCategories = _selectedCategories.isEmpty
        ? availableCategories
        : AssetCategory.values.where(_selectedCategories.contains).toList();

    final visibleAssetCount = math.min(
      _visibleAssetLimit,
      filteredAssets.length,
    );
    final hasMoreAssets = visibleAssetCount < filteredAssets.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.balaiName, overflow: TextOverflow.ellipsis),
      ),
      body: summary == null || activeSummary == null
          ? const AppEmptyState(message: 'Belum ada data pada balai ini')
          : CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      _StatusOverview(summary: activeSummary),
                      if (availableCategories.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Sebaran Infrastruktur',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            if (_selectedCategories.isNotEmpty)
                              TextButton(
                                onPressed: () => setState(() {
                                  _selectedCategories.clear();
                                  _visibleAssetLimit = _assetPageChunk;
                                }),
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                ),
                                child: Text(
                                  'Reset (${_selectedCategories.length})',
                                ),
                              )
                            else
                              const Text(
                                'Ketuk untuk menyaring',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textMuted,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _CategoryGrid(
                          summary: summary,
                          categories: availableCategories,
                          selected: _selectedCategories,
                          onToggle: _toggleCategory,
                        ),
                      ],
                      for (final category in detailCategories) ...[
                        const SizedBox(height: 14),
                        _CategoryDetailCard(
                          category: category,
                          summary: summary,
                          assets: assets
                              .where((asset) => asset.category == category)
                              .toList(),
                        ),
                      ],
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Daftar Aset',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${NumberFormatters.formatInt(filteredAssets.length)} aset',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                                fontFeatures: NumberFormatters.tabularFeatures,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ]),
                  ),
                ),
                if (filteredAssets.isEmpty)
                  const SliverPadding(
                    padding: EdgeInsets.fromLTRB(16, 16, 16, 24),
                    sliver: SliverToBoxAdapter(
                      child: AppEmptyState(
                        compact: true,
                        message: 'Tidak ada aset untuk kategori terpilih',
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    sliver: SliverList.builder(
                      itemCount: visibleAssetCount + (hasMoreAssets ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= visibleAssetCount) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: OutlinedButton(
                              onPressed: () => setState(
                                () => _visibleAssetLimit += _assetPageChunk,
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primary,
                                side: const BorderSide(
                                  color: AppColors.cardBorder,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Text(
                                'Tampilkan lebih banyak (${NumberFormatters.formatInt(filteredAssets.length - visibleAssetCount)} tersisa)',
                              ),
                            ),
                          );
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _AssetTile(asset: filteredAssets[index]),
                        );
                      },
                    ),
                  ),
              ],
            ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.card,
          border: Border(top: BorderSide(color: AppColors.cardBorder)),
        ),
        child: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: FilledButton.icon(
            onPressed: () {
              final shell = context.read<ShellController>();
              Navigator.of(context).pop();
              shell.openMapForBalai(widget.balaiName);
            },
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
            ),
            icon: const Icon(Icons.map_rounded, size: 19),
            label: const Text('Lihat di Peta'),
          ),
        ),
      ),
    );
  }
}

class _StatusOverview extends StatelessWidget {
  const _StatusOverview({required this.summary});

  final BalaiSummary summary;

  @override
  Widget build(BuildContext context) {
    final total = summary.total;
    final segments = <(int, Color)>[
      if (summary.aktif > 0) (summary.aktif, AppColors.aktif),
      if (summary.belumAktif > 0) (summary.belumAktif, AppColors.warning),
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppDecorations.card(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.insights_rounded,
                  color: AppColors.primary,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Ringkasan Status',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Text(
                  '${NumberFormatters.formatInt(total)} aset',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    fontFeatures: NumberFormatters.tabularFeatures,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 14,
            child: total == 0 || segments.isEmpty
                ? Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  )
                : Row(
                    children: [
                      for (var i = 0; i < segments.length; i++) ...[
                        if (i > 0) const SizedBox(width: 4),
                        Expanded(
                          flex: segments[i].$1,
                          child: Container(
                            decoration: BoxDecoration(
                              color: segments[i].$2,
                              borderRadius: BorderRadius.circular(7),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 16),
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _StatusStatColumn(
                    label: 'Aktif',
                    count: summary.aktif,
                    total: total,
                    color: AppColors.aktif,
                  ),
                ),
                const VerticalDivider(
                  width: 24,
                  thickness: 1,
                  color: AppColors.cardBorder,
                ),
                Expanded(
                  child: _StatusStatColumn(
                    label: 'Belum Aktif',
                    count: summary.belumAktif,
                    total: total,
                    color: AppColors.warning,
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

class _StatusStatColumn extends StatelessWidget {
  const _StatusStatColumn({
    required this.label,
    required this.count,
    required this.total,
    required this.color,
  });

  final String label;
  final int count;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              NumberFormatters.formatInt(count),
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: AppColors.textPrimary,
                fontFeatures: NumberFormatters.tabularFeatures,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              NumberFormatters.formatPercent(count, total),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: color,
                fontFeatures: NumberFormatters.tabularFeatures,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CategoryDetailCard extends StatelessWidget {
  const _CategoryDetailCard({
    required this.category,
    required this.summary,
    required this.assets,
  });

  final AssetCategory category;
  final BalaiSummary summary;
  final List<WaterAsset> assets;

  @override
  Widget build(BuildContext context) {
    final (metrics, pills) = _buildData();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppDecorations.card(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: category.softColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(category.icon, color: category.color, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Rincian ${category.label}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (assets.isEmpty)
            Text(
              'Belum ada data ${category.label.toLowerCase()} pada balai ini.',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textMuted,
              ),
            )
          else ...[
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: metrics.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                mainAxisExtent: 82,
              ),
              itemBuilder: (context, index) {
                final metric = metrics[index];
                return _BentoMetricTile(
                  label: metric.label,
                  value: metric.value,
                  unit: metric.unit,
                  accentColor: category.color,
                );
              },
            ),
            if (pills.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final pill in pills)
                    StatusPill(
                      text: pill.text,
                      color: pill.color,
                      softColor: pill.softColor,
                    ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  (List<_DetailMetric>, List<_DetailPill>) _buildData() {
    if (assets.isEmpty) return (const [], const []);

    if (category == AssetCategory.sumur) {
      final metrics = [
        _DetailMetric(
          'Total sumur',
          NumberFormatters.formatInt(summary.sumurTotal),
          'titik',
        ),
        _DetailMetric(
          'Punya debit',
          NumberFormatters.formatInt(summary.sumurWithDebit),
          'sumur',
        ),
        _DetailMetric(
          'Debit pompa',
          NumberFormatters.formatDecimal(summary.debitPompa),
          'L/dtk',
        ),
        _DetailMetric(
          'Luas awal',
          NumberFormatters.formatDecimal(summary.luasLayananAwal),
          'Ha',
        ),
        _DetailMetric(
          'Luas saat ini',
          NumberFormatters.formatDecimal(summary.luasLayananSaatIni),
          'Ha',
        ),
        _DetailMetric(
          'Sumur JIAT',
          NumberFormatters.formatInt(summary.jiatCount),
          'titik',
        ),
      ];
      final pills = [
        _DetailPill(
          'JIAT ${NumberFormatters.formatInt(summary.jiatCount)}',
          AssetCategory.intakeSungai.color,
          AssetCategory.intakeSungai.softColor,
        ),
        _DetailPill(
          'Air Baku ${NumberFormatters.formatInt(summary.airBakuCount)}',
          AssetCategory.mataAir.color,
          AssetCategory.mataAir.softColor,
        ),
        if (summary.campuranCount > 0)
          _DetailPill(
            'Campuran ${NumberFormatters.formatInt(summary.campuranCount)}',
            AssetCategory.pahAbsah.color,
            AssetCategory.pahAbsah.softColor,
          ),
      ];
      return (metrics, pills);
    }

    final debitCount = assets
        .where((a) => a.debit != null && a.debit! > 0)
        .length;
    final totalDebit = assets.fold<double>(0, (sum, a) => sum + (a.debit ?? 0));
    final totalJiwa = assets.fold<num>(
      0,
      (sum, a) => sum + (a.manfaatJiwa ?? 0),
    );
    final aktifCount = assets
        .where(
          (a) =>
              BalaiSummary.classifyOperational(a.statusOperasi) ==
              OperationalGroup.aktif,
        )
        .length;
    final verified = assets
        .where((a) => a.verifyKind == VerifyKind.verified)
        .length;
    final reverify = assets
        .where((a) => a.verifyKind == VerifyKind.reverify)
        .length;

    final statusPills = [
      _DetailPill(
        'Aktif ${NumberFormatters.formatInt(aktifCount)}',
        AppColors.aktif,
        AppColors.aktifSoft,
      ),
      _DetailPill(
        'Terverifikasi ${NumberFormatters.formatInt(verified)}',
        AppColors.primary,
        AppColors.primarySoft,
      ),
      if (reverify > 0)
        _DetailPill(
          'Verifikasi Ulang ${NumberFormatters.formatInt(reverify)}',
          AppColors.warning,
          AppColors.warningSoft,
        ),
    ];

    return switch (category) {
      AssetCategory.mataAir => (
        [
          _DetailMetric(
            'Total mata air',
            NumberFormatters.formatInt(assets.length),
            'titik',
          ),
          _DetailMetric(
            'Punya debit',
            NumberFormatters.formatInt(debitCount),
            'titik',
          ),
          _DetailMetric(
            'Total debit',
            NumberFormatters.formatDecimal(totalDebit),
            'L/dtk',
          ),
          _DetailMetric(
            'Manfaat jiwa',
            NumberFormatters.formatDecimal(totalJiwa.toDouble()),
            'jiwa',
          ),
          _DetailMetric(
            'Dalam CAT',
            NumberFormatters.formatInt(
              assets.where((a) => (a.namaCat ?? '').trim().isNotEmpty).length,
            ),
            'titik',
          ),
          _DetailMetric(
            'Aktif',
            NumberFormatters.formatInt(aktifCount),
            'titik',
          ),
        ],
        statusPills,
      ),
      AssetCategory.intakeSungai => (
        [
          _DetailMetric(
            'Total intake',
            NumberFormatters.formatInt(assets.length),
            'titik',
          ),
          _DetailMetric(
            'Punya debit',
            NumberFormatters.formatInt(debitCount),
            'titik',
          ),
          _DetailMetric(
            'Total debit',
            NumberFormatters.formatDecimal(totalDebit),
            'L/dtk',
          ),
          _DetailMetric(
            'Manfaat jiwa',
            NumberFormatters.formatDecimal(totalJiwa.toDouble()),
            'jiwa',
          ),
          _DetailMetric(
            'Punya sistem',
            NumberFormatters.formatInt(
              assets
                  .where((a) => (a.namaSistem ?? '').trim().isNotEmpty)
                  .length,
            ),
            'unit',
          ),
          _DetailMetric(
            'Aktif',
            NumberFormatters.formatInt(aktifCount),
            'titik',
          ),
        ],
        statusPills,
      ),
      AssetCategory.pahAbsah => (
        [
          _DetailMetric(
            'Total PAH',
            NumberFormatters.formatInt(assets.length),
            'unit',
          ),
          _DetailMetric(
            'Aktif',
            NumberFormatters.formatInt(aktifCount),
            'unit',
          ),
          _DetailMetric(
            'Terverifikasi',
            NumberFormatters.formatInt(verified),
            'unit',
          ),
          _DetailMetric(
            'Koordinat',
            NumberFormatters.formatInt(
              assets.where((a) => a.hasValidCoordinates).length,
            ),
            'valid',
          ),
        ],
        statusPills,
      ),
      AssetCategory.embung => (
        [
          _DetailMetric(
            'Total embung',
            NumberFormatters.formatInt(assets.length),
            'unit',
          ),
          _DetailMetric(
            'Punya debit',
            NumberFormatters.formatInt(debitCount),
            'unit',
          ),
          _DetailMetric(
            'Total debit',
            NumberFormatters.formatDecimal(totalDebit),
            'L/dtk',
          ),
          _DetailMetric(
            'Manfaat jiwa',
            NumberFormatters.formatDecimal(totalJiwa.toDouble()),
            'jiwa',
          ),
        ],
        statusPills,
      ),
      AssetCategory.sumur => (const [], const []),
    };
  }
}

class _DetailMetric {
  const _DetailMetric(this.label, this.value, this.unit);
  final String label;
  final String value;
  final String unit;
}

class _DetailPill {
  const _DetailPill(this.text, this.color, this.softColor);
  final String text;
  final Color color;
  final Color softColor;
}

class _BentoMetricTile extends StatelessWidget {
  const _BentoMetricTile({
    required this.label,
    required this.value,
    required this.unit,
    required this.accentColor,
  });

  final String label;
  final String value;
  final String unit;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: AppColors.textPrimary,
                    fontFeatures: NumberFormatters.tabularFeatures,
                  ),
                ),
              ),
              Text(
                unit,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: accentColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({
    required this.summary,
    required this.categories,
    required this.selected,
    required this.onToggle,
  });

  final BalaiSummary summary;
  final List<AssetCategory> categories;
  final Set<AssetCategory> selected;
  final ValueChanged<AssetCategory> onToggle;

  @override
  Widget build(BuildContext context) {
    final hasSelection = selected.isNotEmpty;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: categories.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 82,
      ),
      itemBuilder: (context, index) {
        final category = categories[index];
        return _CategorySelectTile(
          category: category,
          count: summary.countOf(category),
          isSelected: selected.contains(category),
          dimmed: hasSelection && !selected.contains(category),
          onTap: () => onToggle(category),
        );
      },
    );
  }
}

class _CategorySelectTile extends StatelessWidget {
  const _CategorySelectTile({
    required this.category,
    required this.count,
    required this.isSelected,
    required this.dimmed,
    required this.onTap,
  });

  final AssetCategory category;
  final int count;
  final bool isSelected;
  final bool dimmed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bgColor = isSelected ? category.softColor : AppColors.card;
    final borderColor = isSelected
        ? category.color
        : dimmed
        ? AppColors.cardBorder
        : category.color.withValues(alpha: 0.35);

    return Container(
      decoration: AppDecorations.card(
        color: bgColor,
        radius: 14,
        borderColor: borderColor,
        borderWidth: isSelected ? 1.8 : 1,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: category.softColor,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(category.icon, color: category.color, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        NumberFormatters.formatInt(count),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          fontFeatures: NumberFormatters.tabularFeatures,
                        ),
                      ),
                      Text(
                        category.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  isSelected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: isSelected ? category.color : AppColors.cardBorder,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AssetTile extends StatelessWidget {
  const _AssetTile({required this.asset});

  final WaterAsset asset;

  @override
  Widget build(BuildContext context) {
    final group = BalaiSummary.classifyOperational(asset.statusOperasi);
    final (color, soft) = switch (group) {
      OperationalGroup.aktif => (AppColors.aktif, AppColors.aktifSoft),
      OperationalGroup.belumAktif => (AppColors.warning, AppColors.warningSoft),
    };

    return Container(
      decoration: AppDecorations.card(radius: 14),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => showModalBottomSheet(
            context: context,
            showDragHandle: true,
            backgroundColor: AppColors.card,
            isScrollControlled: true,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            builder: (_) => AssetDetailSheet(asset: asset),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: asset.category.softColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    asset.category.icon,
                    size: 20,
                    color: asset.category.color,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        asset.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${asset.category.label} • ${asset.alamat}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      StatusPill(
                        text: group.label,
                        color: color,
                        softColor: soft,
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

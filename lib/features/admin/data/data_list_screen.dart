import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/number_formatters.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_lottie_loading.dart';
import '../../../data/auth_service.dart';
import '../../../data/water_asset_repository.dart';
import '../../../models/balai_summary.dart';
import '../../../models/water_asset.dart';
import '../../shell/shell_controller.dart';
import 'balai_detail_screen.dart';

/// Tab 2 (Infrastruktur ATAB): ringkasan KPI nasional/balai dan daftar Balai Wilayah Sungai (BWS).
/// Memakai cache lokal repository (`balaiSummaries`) dan `ListView.builder` bertahap agar
/// tetap ringan pada 10.000+ data.
class DataListScreen extends StatefulWidget {
  const DataListScreen({super.key});

  @override
  State<DataListScreen> createState() => _DataListScreenState();
}

class _DataListScreenState extends State<DataListScreen> {
  static const _pageChunk = 25;

  final ScrollController _scrollController = ScrollController();
  String _query = '';
  int _visibleLimit = _pageChunk;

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
    if (pos.pixels >= pos.maxScrollExtent - 240) {
      setState(() => _visibleLimit += _pageChunk);
    }
  }

  void _openDetail(BalaiSummary summary) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BalaiDetailScreen(balaiName: summary.name),
      ),
    );
  }

  void _openMap(BalaiSummary summary) {
    context.read<ShellController>().openMapForBalai(summary.name);
  }

  @override
  Widget build(BuildContext context) {
    final repository = context.watch<WaterAssetRepository>();
    final auth = context.watch<AuthService>();
    final summaries = repository.balaiSummaries;
    final query = _query.trim().toLowerCase();
    final filtered = query.isEmpty
        ? summaries
        : summaries
              .where((summary) => summary.name.toLowerCase().contains(query))
              .toList();
    final displayCount = math.min(_visibleLimit, filtered.length);

    final title = !auth.isLoggedIn
        ? 'Infrastruktur ATAB • Publik'
        : auth.isOperator && auth.balaiNama != null
        ? 'Infrastruktur ATAB • ${auth.balaiNama}'
        : 'Infrastruktur ATAB';

    final showCategoryCards =
        summaries.isNotEmpty ||
        (!repository.isInitialLoading && repository.errorMessage == null);

    return Scaffold(
      appBar: AppBar(
        title: Text(title, overflow: TextOverflow.ellipsis),
      ),
      body: Column(
        children: [
          if (showCategoryCards) const _CategoryOverviewRow(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: DecoratedBox(
              decoration: AppDecorations.card(radius: 14),
              child: TextField(
                onChanged: (value) => setState(() {
                  _query = value;
                  _visibleLimit = _pageChunk;
                }),
                decoration: const InputDecoration(
                  hintText: 'Cari nama balai atau BWS...',
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: AppColors.textMuted,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  fillColor: Colors.transparent,
                ),
              ),
            ),
          ),
          Expanded(
            child: repository.isInitialLoading && summaries.isEmpty
                ? const AppLottieLoading(message: 'Memuat data...')
                : repository.errorMessage != null && summaries.isEmpty
                ? _ErrorState(
                    message: repository.errorMessage!,
                    onRetry: () => repository.refresh(),
                  )
                : filtered.isEmpty
                ? AppEmptyState(
                    message: query.isEmpty
                        ? 'Belum ada data'
                        : 'Balai tidak ditemukan',
                  )
                : RefreshIndicator(
                    onRefresh: repository.refresh,
                    child: ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      itemCount: displayCount,
                      itemBuilder: (context, index) {
                        final summary = filtered[index];
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: index == displayCount - 1 ? 0 : 12,
                          ),
                          child: _BalaiCard(
                            summary: summary,
                            onTap: () => _openMap(summary),
                            onDetail: () => _openDetail(summary),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _CategoryOverviewRow extends StatelessWidget {
  const _CategoryOverviewRow();

  static const _categories = [
    AssetCategory.sumur,
    AssetCategory.mataAir,
    AssetCategory.intakeSungai,
    AssetCategory.pahAbsah,
    AssetCategory.embung,
  ];

  @override
  Widget build(BuildContext context) {
    final repository = context.watch<WaterAssetRepository>();
    return SizedBox(
      height: 118,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
        itemCount: _categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final category = _categories[index];
          return _CategoryStatCard(
            category: category,
            count: repository.loadedCountOf(category),
            isLoading: repository.isCategoryLoading(category),
          );
        },
      ),
    );
  }
}

class _CategoryStatCard extends StatelessWidget {
  const _CategoryStatCard({
    required this.category,
    required this.count,
    required this.isLoading,
  });

  final AssetCategory category;
  final int count;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 138,
      decoration: AppDecorations.card(radius: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(height: 3.5, color: category.color),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: category.softColor,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(
                            category.icon,
                            color: category.color,
                            size: 16,
                          ),
                        ),
                        if (isLoading)
                          SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: category.color,
                            ),
                          ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          NumberFormatters.formatInt(count),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: AppColors.textPrimary,
                            fontFeatures: NumberFormatters.tabularFeatures,
                          ),
                        ),
                        const SizedBox(height: 1),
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
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BalaiCard extends StatelessWidget {
  const _BalaiCard({
    required this.summary,
    required this.onTap,
    required this.onDetail,
  });

  final BalaiSummary summary;
  final VoidCallback onTap;
  final VoidCallback onDetail;

  List<AssetCategory> get _gridCategories {
    final base = [
      AssetCategory.sumur,
      AssetCategory.mataAir,
      AssetCategory.intakeSungai,
      AssetCategory.pahAbsah,
    ];
    if (summary.countOf(AssetCategory.embung) > 0) {
      return [...base, AssetCategory.embung];
    }
    return base;
  }

  @override
  Widget build(BuildContext context) {
    final categories = _gridCategories;
    final rows = <List<AssetCategory>>[];
    for (var i = 0; i < categories.length; i += 2) {
      rows.add(
        categories.sublist(
          i,
          (i + 2) > categories.length ? categories.length : i + 2,
        ),
      );
    }

    return Container(
      decoration: AppDecorations.card(radius: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.account_balance_rounded,
                            color: AppColors.primary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                summary.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${NumberFormatters.formatInt(summary.total)} infrastruktur',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textMuted,
                                  fontFeatures:
                                      NumberFormatters.tabularFeatures,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Tooltip(
                          message: 'Lihat di Peta',
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: AppColors.accentBlueSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.map_outlined,
                              size: 18,
                              color: AppColors.accentBlue,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    for (var r = 0; r < rows.length; r++) ...[
                      Row(
                        children: [
                          Expanded(
                            child: _CategoryCountPill(
                              category: rows[r][0],
                              count: summary.countOf(rows[r][0]),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: rows[r].length > 1
                                ? _CategoryCountPill(
                                    category: rows[r][1],
                                    count: summary.countOf(rows[r][1]),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                      if (r < rows.length - 1) const SizedBox(height: 8),
                    ],
                  ],
                ),
              ),
            ),
            const Divider(height: 1, color: AppColors.cardBorder),
            Material(
              color: const Color(0xFFF8FAFC),
              child: InkWell(
                onTap: onDetail,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Lihat Detail →',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryCountPill extends StatelessWidget {
  const _CategoryCountPill({required this.category, required this.count});

  final AssetCategory category;
  final int count;

  @override
  Widget build(BuildContext context) {
    final hasItems = count > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: hasItems ? category.softColor : AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: hasItems
              ? category.color.withValues(alpha: 0.18)
              : AppColors.cardBorder,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: hasItems ? category.color : AppColors.textMuted,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              '${NumberFormatters.formatInt(count)} ${category.label}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: hasItems ? AppColors.textPrimary : AppColors.textMuted,
                fontFeatures: NumberFormatters.tabularFeatures,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.tidakAktifSoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.error_outline_rounded,
                size: 32,
                color: AppColors.tidakAktif,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

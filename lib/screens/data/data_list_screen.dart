import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/auth_service.dart';
import '../../data/water_asset_repository.dart';
import '../../models/water_asset.dart';
import '../../theme/app_theme.dart';
import '../../widgets/status_pill.dart';
import '../shared/asset_detail_sheet.dart';

class DataListScreen extends StatefulWidget {
  const DataListScreen({super.key});

  @override
  State<DataListScreen> createState() => _DataListScreenState();
}

class _DataListScreenState extends State<DataListScreen> {
  String _query = '';
  AssetCategory? _filter;

  void _openDetail(WaterAsset asset) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AssetDetailSheet(asset: asset),
    );
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Keluar'),
        content: const Text('Yakin ingin keluar dari akun ini?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.tidakAktif, minimumSize: const Size(0, 40)),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await context.read<AuthService>().logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final repository = context.watch<WaterAssetRepository>();
    final allAssets = repository.allAssets;

    var filtered = _filter == null ? allAssets : allAssets.where((a) => a.category == _filter).toList();
    if (_query.isNotEmpty) {
      filtered = filtered.where((a) => a.name.toLowerCase().contains(_query.toLowerCase())).toList();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Data Infrastruktur'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded, size: 20),
            onPressed: _confirmLogout,
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 100,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              children: [
                for (final category in AssetCategory.values) ...[
                  _CategoryStatCard(
                    category: category,
                    loaded: repository.loadedCountOf(category),
                    isLoading: repository.isCategoryLoading(category),
                    selected: _filter == category,
                    onTap: () => setState(() => _filter = _filter == category ? null : category),
                  ),
                  const SizedBox(width: 10),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                hintText: 'Cari nama titik...',
                prefixIcon: Icon(Icons.search_rounded, size: 20),
              ),
            ),
          ),
          Expanded(
            child: repository.isInitialLoading
                ? const Center(child: CircularProgressIndicator())
                : repository.errorMessage != null && allAssets.isEmpty
                    ? _ErrorState(
                        message: repository.errorMessage!,
                        onRetry: () => repository.loadInitial(),
                      )
                    : filtered.isEmpty
                        ? _EmptyState(hasQuery: _query.isNotEmpty)
                        : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final asset = filtered[index];
                          return _AssetCard(asset: asset, onTap: () => _openDetail(asset));
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _CategoryStatCard extends StatelessWidget {
  const _CategoryStatCard({
    required this.category,
    required this.loaded,
    required this.isLoading,
    required this.selected,
    required this.onTap,
  });

  final AssetCategory category;
  final int loaded;
  final bool isLoading;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 128,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? category.softColor : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? category.color : const Color(0xFFE4EBEF), width: selected ? 1.4 : 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(category.icon, color: category.color, size: 18),
                if (isLoading)
                  SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 2, color: category.color),
                  ),
              ],
            ),
            Text(
              '$loaded',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: category.color),
            ),
            const SizedBox(height: 2),
            Text(
              category.label,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Color(0xFF7B93A0)),
            ),
          ],
        ),
      ),
    );
  }
}

class _AssetCard extends StatelessWidget {
  const _AssetCard({required this.asset, required this.onTap});

  final WaterAsset asset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isAktif = (asset.statusOperasi ?? '').toLowerCase() == 'operasi';
    final categoryColor = asset.category.color;
    final categorySoft = asset.category.softColor;
    final statusColor = isAktif ? AppColors.aktif : AppColors.tidakAktif;
    final statusSoft = isAktif ? AppColors.aktifSoft : AppColors.tidakAktifSoft;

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
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: categorySoft, borderRadius: BorderRadius.circular(14)),
                child: Icon(asset.category.icon, color: categoryColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(asset.name, style: Theme.of(context).textTheme.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 3),
                    Text(asset.alamat, style: Theme.of(context).textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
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
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF7B93A0)),
            ],
          ),
        ),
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
              decoration: BoxDecoration(color: AppColors.tidakAktifSoft, borderRadius: BorderRadius.circular(20)),
              child: const Icon(Icons.error_outline_rounded, size: 32, color: AppColors.tidakAktif),
            ),
            const SizedBox(height: 14),
            Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.hasQuery});

  final bool hasQuery;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: AppColors.surfaceAlt, borderRadius: BorderRadius.circular(20)),
            child: Icon(
              hasQuery ? Icons.search_off_rounded : Icons.water_drop_outlined,
              size: 32,
              color: const Color(0xFF7B93A0),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            hasQuery ? 'Data tidak ditemukan' : 'Belum ada data',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

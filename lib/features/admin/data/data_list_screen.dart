import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/shared/asset_detail_sheet.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/verify_cards.dart';
import '../../../data/auth_service.dart';
import '../../../data/water_asset_repository.dart';
import '../../../models/water_asset.dart';

/// Tab Data admin — divisualkan ala list operator (acuan desain baku):
/// kartu kategori + search + chip verifikasi + kartu verify + dialog/error
/// konsisten pola tombol operator.
class DataListScreen extends StatefulWidget {
  const DataListScreen({super.key});

  @override
  State<DataListScreen> createState() => _DataListScreenState();
}

class _DataListScreenState extends State<DataListScreen> {
  String _query = '';
  AssetCategory? _filter;
  VerifyKind? _verifyFilter;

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
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.tidakAktif,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 20),
            ),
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

  bool _matches(WaterAsset a) {
    if (_verifyFilter != null && a.verifyKind != _verifyFilter) return false;
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return a.name.toLowerCase().contains(q) ||
        (a.kodeIntegrasi ?? '').toLowerCase().contains(q) ||
        (a.balai ?? '').toLowerCase().contains(q) ||
        (a.kota ?? '').toLowerCase().contains(q) ||
        (a.provinsi ?? '').toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final repository = context.watch<WaterAssetRepository>();
    final allAssets = repository.allAssets;

    var filtered = _filter == null ? allAssets : allAssets.where((a) => a.category == _filter).toList();
    filtered = filtered.where(_matches).toList();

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
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                hintText: 'Cari kode, nama, wilayah, balai...',
                prefixIcon: Icon(Icons.search_rounded, size: 20),
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                OpFilterChip(
                  label: 'Semua',
                  selected: _verifyFilter == null,
                  onTap: () => setState(() => _verifyFilter = null),
                ),
                for (final kind in VerifyKind.values) ...[
                  const SizedBox(width: 8),
                  OpFilterChip(
                    label: kind.label,
                    selected: _verifyFilter == kind,
                    onTap: () => setState(() => _verifyFilter = _verifyFilter == kind ? null : kind),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: repository.isInitialLoading
                ? const Center(child: CircularProgressIndicator())
                : repository.errorMessage != null && allAssets.isEmpty
                    ? _ErrorState(
                        message: repository.errorMessage!,
                        onRetry: () => repository.loadInitial(),
                      )
                    : filtered.isEmpty
                        ? _EmptyState(hasQuery: _query.isNotEmpty || _verifyFilter != null)
                        : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final asset = filtered[index];
                          return AssetVerifyCard(asset: asset, onTap: () => _openDetail(asset));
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
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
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

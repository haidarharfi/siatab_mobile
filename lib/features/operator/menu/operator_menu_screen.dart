import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/water_asset_repository.dart';
import '../../../models/water_asset.dart';
import '../data/operator_list_screen.dart';

/// Tab 3 — hub kategori ala menu web: grup AIR BAKU & AIR TANAH.
/// Ketuk kategori → halaman list datanya dulu (tambah data via FAB di list).
class OperatorMenuScreen extends StatelessWidget {
  const OperatorMenuScreen({super.key});

  void _bukaList(BuildContext context, AssetCategory category) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => OperatorListScreen(category: category)),
    );
  }

  void _bukaEmbung(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const OperatorListScreen.embung()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repository = context.watch<WaterAssetRepository>();
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Data')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _GroupCard(
            title: 'AIR BAKU',
            icon: Icons.water_rounded,
            children: [
              _KategoriTile(
                category: AssetCategory.intakeSungai,
                count: repository.loadedCountOf(AssetCategory.intakeSungai),
                loading: repository.isCategoryLoading(AssetCategory.intakeSungai),
                onTap: () => _bukaList(context, AssetCategory.intakeSungai),
              ),
              _KategoriTile(
                category: AssetCategory.pahAbsah,
                count: repository.loadedCountOf(AssetCategory.pahAbsah),
                loading: repository.isCategoryLoading(AssetCategory.pahAbsah),
                onTap: () => _bukaList(context, AssetCategory.pahAbsah),
              ),
              _KategoriTile.custom(
                icon: Icons.landscape_outlined,
                color: const Color(0xFF0D47A1),
                soft: const Color(0xFFDCEBFB),
                title: 'Embung',
                subtitle: 'Ketuk untuk lihat data',
                onTap: () => _bukaEmbung(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _GroupCard(
            title: 'AIR TANAH',
            icon: Icons.landscape_rounded,
            children: [
              _KategoriTile(
                category: AssetCategory.mataAir,
                count: repository.loadedCountOf(AssetCategory.mataAir),
                loading: repository.isCategoryLoading(AssetCategory.mataAir),
                onTap: () => _bukaList(context, AssetCategory.mataAir),
              ),
              _KategoriTile(
                category: AssetCategory.sumur,
                count: repository.loadedCountOf(AssetCategory.sumur),
                loading: repository.isCategoryLoading(AssetCategory.sumur),
                onTap: () => _bukaList(context, AssetCategory.sumur),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.title, required this.icon, required this.children});

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE4EBEF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
            child: Row(
              children: [
                Icon(icon, size: 18, color: const Color(0xFF0B6E99)),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: const Color(0xFF0B6E99),
                        letterSpacing: 1.1,
                      ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          for (final child in children) child,
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

class _KategoriTile extends StatelessWidget {
  const _KategoriTile({
    required this.category,
    required this.count,
    required this.loading,
    required this.onTap,
  })  : icon = null,
        color = null,
        soft = null,
        title = null,
        subtitle = null;

  const _KategoriTile.custom({
    required this.icon,
    required this.color,
    required this.soft,
    required this.title,
    required this.subtitle,
    required this.onTap,
  })  : category = null,
        count = 0,
        loading = false;

  final AssetCategory? category;
  final int count;
  final bool loading;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? color;
  final Color? soft;
  final String? title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final resolvedIcon = icon ?? category!.icon;
    final resolvedColor = color ?? category!.color;
    final resolvedSoft = soft ?? category!.softColor;
    final resolvedTitle = title ?? category!.label;
    final resolvedSubtitle = subtitle ?? (loading ? 'Memuat...' : '$count data');
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      leading: Container(
        width: 44, height: 44,
        decoration: BoxDecoration(color: resolvedSoft, borderRadius: BorderRadius.circular(13)),
        child: Icon(resolvedIcon, color: resolvedColor, size: 22),
      ),
      title: Text(resolvedTitle, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 15)),
      subtitle: Text(resolvedSubtitle, style: const TextStyle(fontSize: 12)),
      trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF7B93A0)),
      onTap: onTap,
    );
  }
}

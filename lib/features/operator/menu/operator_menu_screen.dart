import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/number_formatters.dart';
import '../../../data/auth_service.dart';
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
    final auth = context.watch<AuthService>();
    final title = auth.isOperator && auth.balaiNama != null
        ? 'Tata Kelola Data • ${auth.balaiNama}'
        : 'Tata Kelola Data';
    return Scaffold(
      appBar: AppBar(
        title: Text(title, overflow: TextOverflow.ellipsis),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (auth.isPengawas)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: AppDecorations.card(
                color: AppColors.accentBlueSoft,
                borderColor: AppColors.accentBlue.withValues(alpha: 0.25),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.shield_rounded,
                    size: 18,
                    color: AppColors.accentBlue,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Mode Pengawas: pantau kelengkapan dan status verifikasi aset lintas kategori.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          _GroupCard(
            title: 'AIR BAKU',
            icon: Icons.water_rounded,
            children: [
              _KategoriTile(
                category: AssetCategory.intakeSungai,
                count: repository.loadedCountOf(AssetCategory.intakeSungai),
                loading: repository.isCategoryLoading(
                  AssetCategory.intakeSungai,
                ),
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
  const _GroupCard({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppDecorations.card(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                child: Row(
                  children: [
                    Icon(icon, size: 18, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Text(
                      title,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: AppColors.primary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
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
        ),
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
  }) : icon = null,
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
  }) : category = null,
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
    final resolvedSubtitle =
        subtitle ??
        (loading
            ? 'Memuat...'
            : '${NumberFormatters.formatInt(count)} data');
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: resolvedSoft,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(resolvedIcon, color: resolvedColor, size: 22),
      ),
      title: Text(
        resolvedTitle,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 15),
      ),
      subtitle: Text(resolvedSubtitle, style: const TextStyle(fontSize: 12)),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: Color(0xFF7B93A0),
      ),
      onTap: onTap,
    );
  }
}

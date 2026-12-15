import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/water_asset.dart';

/// Lembar pencarian aset untuk peta: cari berdasarkan nama, kode,
/// wilayah (provinsi/kota/kecamatan/desa) atau balai. Mengembalikan aset
/// yang dipilih, atau null bila ditutup.
class AssetSearchSheet extends StatefulWidget {
  const AssetSearchSheet({super.key, required this.assets});

  final List<WaterAsset> assets;

  static Future<WaterAsset?> show(
    BuildContext context,
    List<WaterAsset> assets,
  ) {
    return showModalBottomSheet<WaterAsset>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AssetSearchSheet(assets: assets),
    );
  }

  @override
  State<AssetSearchSheet> createState() => _AssetSearchSheetState();
}

class _AssetSearchSheetState extends State<AssetSearchSheet> {
  static const _maxResults = 60;

  final _controller = TextEditingController();
  late final List<(WaterAsset, String)> _index = [
    for (final asset in widget.assets) (asset, _haystack(asset)),
  ];
  AssetCategory? _category;
  String _query = '';

  static String _haystack(WaterAsset a) => [
    a.name,
    a.kodeIntegrasi,
    a.kodeSumur,
    a.namaSistem,
    a.kelurahan,
    a.kecamatan,
    a.kota,
    a.provinsi,
    a.balai,
  ].whereType<String>().join(' | ').toLowerCase();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<WaterAsset> get _results {
    final words = _query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return const [];
    final matches = <(WaterAsset, int)>[];
    for (final (asset, haystack) in _index) {
      if (_category != null && asset.category != _category) continue;
      if (!words.every(haystack.contains)) continue;
      // Nama yang diawali kata kunci tampil lebih dulu.
      final name = asset.name.toLowerCase();
      final rank = name.startsWith(words.first)
          ? 0
          : name.contains(words.first)
          ? 1
          : 2;
      matches.add((asset, rank));
    }
    matches.sort((a, b) {
      final byRank = a.$2.compareTo(b.$2);
      return byRank != 0 ? byRank : a.$1.name.compareTo(b.$1.name);
    });
    return [for (final (asset, _) in matches.take(_maxResults)) asset];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final results = _results;
    final height = MediaQuery.sizeOf(context).height * 0.85;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: height - bottomInset * 0.5,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Text(
                'Cari Aset',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                key: const Key('asset_search_field'),
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: 'Nama, kode, desa, kecamatan, kota, balai…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Hapus',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _controller.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _chip('Semua', null),
                  for (final category in AssetCategory.values)
                    _chip(category.label, category),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Expanded(child: _buildBody(theme, results)),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, AssetCategory? category) {
    final selected = _category == category;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _category = category),
        selectedColor: (category?.color ?? AppColors.primary).withValues(
          alpha: 0.15,
        ),
        labelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected
              ? (category?.color ?? AppColors.primary)
              : AppColors.textMuted,
        ),
        visualDensity: VisualDensity.compact,
      ),
    );
  }

  Widget _buildBody(ThemeData theme, List<WaterAsset> results) {
    if (widget.assets.isEmpty) {
      return const _Hint(
        icon: Icons.cloud_download_outlined,
        text: 'Data aset belum termuat. Coba lagi setelah peta selesai memuat.',
      );
    }
    if (_query.trim().isEmpty) {
      return _Hint(
        icon: Icons.travel_explore_rounded,
        text:
            'Ketik minimal satu kata untuk mencari di '
            '${widget.assets.length} aset.',
      );
    }
    if (results.isEmpty) {
      return const _Hint(
        icon: Icons.search_off_rounded,
        text: 'Tidak ada aset yang cocok.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 24),
      itemCount: results.length + (results.length >= _maxResults ? 1 : 0),
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 64),
      itemBuilder: (context, i) {
        if (i == results.length) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Menampilkan $_maxResults hasil teratas — perjelas kata kunci.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          );
        }
        final asset = results[i];
        final place = [
          asset.kelurahan,
          asset.kecamatan,
          asset.kota,
          asset.provinsi,
        ].whereType<String>().where((s) => s.trim().isNotEmpty).join(', ');
        final code = asset.kodeIntegrasi ?? asset.kodeSumur;
        return ListTile(
          onTap: () => Navigator.of(context).pop(asset),
          leading: CircleAvatar(
            backgroundColor: asset.category.softColor,
            child: Icon(
              asset.category.icon,
              color: asset.category.color,
              size: 20,
            ),
          ),
          title: Text(
            asset.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          subtitle: Text(
            [
              asset.category.label,
              if (code != null && code.trim().isNotEmpty) code,
              if (place.isNotEmpty) place,
            ].join(' · '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          trailing: const Icon(
            Icons.my_location_rounded,
            size: 18,
            color: AppColors.primary,
          ),
        );
      },
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: AppColors.textMuted),
            const SizedBox(height: 10),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/shared/asset_detail_sheet.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_lottie_loading.dart';
import '../../../core/widgets/verify_cards.dart';
import '../../../data/water_asset_repository.dart';
import '../../../models/water_asset.dart';
import '../embung/embung_form_screen.dart';
import '../intake_sungai/intake_sungai_form_screen.dart';
import '../mata_air/mata_air_form_screen.dart';
import '../pah/pah_form_screen.dart';
import '../sumur/sumur_form_screen.dart';

/// Halaman list data per kategori (ala web SIATAB):
/// metrik verifikasi + search + filter + kartu item + FAB tambah draft.
///
/// [category] null tidak lagi dipakai: embung kini punya kategori sendiri dan
/// datanya dibaca dari endpoint publik `/api/public/embung`.
class OperatorListScreen extends StatefulWidget {
  const OperatorListScreen({super.key, required this.category});

  const OperatorListScreen.embung({super.key})
    : category = AssetCategory.embung;

  final AssetCategory? category;

  bool get isEmbung => category == AssetCategory.embung;

  @override
  State<OperatorListScreen> createState() => _OperatorListScreenState();
}

class _OperatorListScreenState extends State<OperatorListScreen> {
  String _query = '';
  VerifyKind? _filter;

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

  void _tambah() {
    final category = widget.category;
    if (category == null) {
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const EmbungFormScreen()));
      return;
    }
    switch (category) {
      case AssetCategory.intakeSungai:
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const IntakeSungaiFormScreen()),
        );
      case AssetCategory.pahAbsah:
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const PahFormScreen()));
      case AssetCategory.mataAir:
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const MataAirFormScreen()));
      case AssetCategory.sumur:
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const SumurFormScreen()));
      case AssetCategory.embung:
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const EmbungFormScreen()));
    }
  }

  bool _matches(WaterAsset a) {
    if (_filter != null && a.verifyKind != _filter) return false;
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
    final category = widget.category;
    final assets = category == null
        ? const <WaterAsset>[]
        : repository.allAssets.where((a) => a.category == category).toList();
    final filtered = assets.where(_matches).toList();

    final total = assets.length;
    final verified = assets
        .where((a) => a.verifyKind == VerifyKind.verified)
        .length;
    final reverify = assets
        .where((a) => a.verifyKind == VerifyKind.reverify)
        .length;
    final unverified = total - verified - reverify;

    // Embung kini punya kategori sendiri (data dari endpoint publik).
    final title = category?.label ?? 'Embung';
    final loading =
        category != null &&
        repository.isCategoryLoading(category) &&
        assets.isEmpty;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _tambah,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah'),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 92,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              children: [
                OpMetricCard(
                  title: 'Total Data',
                  value: '$total',
                  color: const Color(0xFF1976D2),
                  soft: const Color(0xFFDCEBFB),
                ),
                const SizedBox(width: 10),
                OpMetricCard(
                  title: 'Terverifikasi',
                  value: '$verified',
                  color: AppColors.aktif,
                  soft: AppColors.aktifSoft,
                ),
                const SizedBox(width: 10),
                OpMetricCard(
                  title: 'Verifikasi Ulang',
                  value: '$reverify',
                  color: const Color(0xFFEF6C00),
                  soft: const Color(0xFFFBEEDF),
                ),
                const SizedBox(width: 10),
                OpMetricCard(
                  title: 'Belum Verifikasi',
                  value: '$unverified',
                  color: const Color(0xFF7B93A0),
                  soft: AppColors.surfaceAlt,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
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
                  selected: _filter == null,
                  onTap: () => setState(() => _filter = null),
                ),
                for (final kind in VerifyKind.values) ...[
                  const SizedBox(width: 8),
                  OpFilterChip(
                    label: kind.label,
                    selected: _filter == kind,
                    onTap: () =>
                        setState(() => _filter = _filter == kind ? null : kind),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: loading
                ? const AppLottieLoading(size: 96, message: 'Memuat data...')
                : filtered.isEmpty
                ? AppEmptyState(
                    compact: true,
                    message: _query.isNotEmpty || _filter != null
                        ? 'Data tidak ditemukan'
                        : 'Belum ada data',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, i) => AssetVerifyCard(
                      asset: filtered[i],
                      onTap: () => _openDetail(filtered[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

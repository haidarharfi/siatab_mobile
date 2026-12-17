import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_empty_state.dart';
import '../../core/widgets/app_lottie_loading.dart';
import '../../core/widgets/verify_cards.dart';
import '../../data/auth_service.dart';
import '../../data/water_asset_repository.dart';
import '../../models/water_asset.dart';
import 'verification_detail_screen.dart';

/// Antrean verifikasi: data yang belum terverifikasi atau perlu verifikasi
/// ulang, per kategori yang boleh diverifikasi akun ini.
class VerificationQueueScreen extends StatefulWidget {
  const VerificationQueueScreen({super.key, this.initialCategory});

  final AssetCategory? initialCategory;

  @override
  State<VerificationQueueScreen> createState() =>
      _VerificationQueueScreenState();
}

class _VerificationQueueScreenState extends State<VerificationQueueScreen> {
  AssetCategory? _category;
  VerifyKind? _filter;
  String _query = '';

  /// Balai terpilih (huruf kecil); `null` = semua balai wilayah akun.
  String? _balai;

  List<AssetCategory> _allowed(AuthService auth) => [
    for (final c in AssetCategory.values)
      if (auth.canVerifyCategory(c)) c,
  ];

  bool _matches(WaterAsset a) {
    if (a.verifyKind == VerifyKind.verified) return false;
    if (_balai != null && (a.balai ?? '').trim().toLowerCase() != _balai) {
      return false;
    }
    if (_filter != null && a.verifyKind != _filter) return false;
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return a.name.toLowerCase().contains(q) ||
        (a.kodeIntegrasi ?? '').toLowerCase().contains(q) ||
        (a.balai ?? '').toLowerCase().contains(q) ||
        (a.kota ?? '').toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final repository = context.watch<WaterAssetRepository>();
    final allowed = _allowed(auth);
    if (allowed.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Antrean Verifikasi')),
        body: AppEmptyState(
          message:
              'Akun ini tidak punya izin verifikasi.\n${AuthService.contactAdminHint}',
        ),
      );
    }
    final category = allowed.contains(_category)
        ? _category!
        : allowed.contains(widget.initialCategory)
        ? widget.initialCategory!
        : allowed.first;

    final pendingOf = {
      for (final c in allowed)
        c: repository
            .assetsOf(c)
            .where((a) => a.verifyKind != VerifyKind.verified)
            .length,
    };
    final items = repository.assetsOf(category).where(_matches).toList();
    final loading =
        repository.isCategoryLoading(category) &&
        repository.assetsOf(category).isEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Antrean Verifikasi')),
      body: Column(
        children: [
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final c in allowed) ...[
                  ChoiceChip(
                    label: Text('${c.label} (${pendingOf[c]})'),
                    selected: c == category,
                    onSelected: (_) => setState(() {
                      _category = c;
                      _balai = null;
                    }),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          _BalaiPicker(
            pending: repository
                .assetsOf(category)
                .where((a) => a.verifyKind != VerifyKind.verified),
            selected: _balai,
            onChanged: (b) => setState(() => _balai = b),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Cari kode, nama, balai, kota...',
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
                for (final kind in const [
                  VerifyKind.unverified,
                  VerifyKind.reverify,
                ]) ...[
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${items.length} data menunggu verifikasi',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          Expanded(
            child: loading
                ? const AppLottieLoading(size: 96, message: 'Memuat data...')
                : items.isEmpty
                ? const AppEmptyState(
                    compact: true,
                    message: 'Tidak ada data yang menunggu verifikasi',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, i) => AssetVerifyCard(
                      asset: items[i],
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => VerificationDetailScreen(
                            asset: items[i],
                            queue: items,
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Pilihan balai (padanan "pilih balai" di halaman verifikasi website):
/// daftar balai wilayah akun, diurutkan dari antrean terbanyak.
class _BalaiPicker extends StatelessWidget {
  const _BalaiPicker({
    required this.pending,
    required this.selected,
    required this.onChanged,
  });

  final Iterable<WaterAsset> pending;
  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final counts = <String, int>{};
    final labels = <String, String>{};
    for (final a in pending) {
      final name = (a.balai ?? '').trim();
      if (name.isEmpty) continue;
      final key = name.toLowerCase();
      counts[key] = (counts[key] ?? 0) + 1;
      labels[key] = name;
    }
    final keys = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    final label = selected == null
        ? 'Semua balai (${keys.length})'
        : '${labels[selected] ?? selected} (${counts[selected] ?? 0})';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(44),
          alignment: Alignment.centerLeft,
        ),
        icon: const Icon(Icons.apartment_rounded, size: 18),
        label: Row(
          children: [
            Expanded(child: Text(label, overflow: TextOverflow.ellipsis)),
            const Icon(Icons.expand_more_rounded),
          ],
        ),
        onPressed: () async {
          final picked = await showModalBottomSheet<String>(
            context: context,
            showDragHandle: true,
            isScrollControlled: true,
            builder: (ctx) => SizedBox(
              height: MediaQuery.sizeOf(ctx).height * 0.7,
              child: ListView(
                children: [
                  ListTile(
                    leading: const Icon(Icons.select_all_rounded),
                    title: const Text('Semua balai'),
                    trailing: selected == null
                        ? const Icon(Icons.check_rounded)
                        : null,
                    onTap: () => Navigator.pop(ctx, ''),
                  ),
                  for (final key in keys)
                    ListTile(
                      title: Text(labels[key]!),
                      subtitle: Text('${counts[key]} menunggu verifikasi'),
                      trailing: key == selected
                          ? const Icon(Icons.check_rounded)
                          : null,
                      onTap: () => Navigator.pop(ctx, key),
                    ),
                ],
              ),
            ),
          );
          if (picked == null) return;
          onChanged(picked.isEmpty ? null : picked);
        },
      ),
    );
  }
}

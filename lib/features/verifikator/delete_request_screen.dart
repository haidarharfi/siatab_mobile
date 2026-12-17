import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_empty_state.dart';
import '../../core/widgets/app_success_overlay.dart';
import '../../data/auth_service.dart';
import '../../data/verification_service.dart';
import '../../data/water_asset_repository.dart';
import '../../models/water_asset.dart';
import 'verification_detail_screen.dart' show compactButtonSize;

/// Persetujuan pengajuan hapus data dari operator (padanan halaman
/// "...DeleteRequestVerification" website).
class DeleteRequestScreen extends StatefulWidget {
  const DeleteRequestScreen({super.key});

  @override
  State<DeleteRequestScreen> createState() => _DeleteRequestScreenState();
}

class _DeleteRequestScreenState extends State<DeleteRequestScreen> {
  late final List<AssetCategory> _categories;
  AssetCategory? _category;
  Map<AssetCategory, int> _counts = const {};
  final Map<AssetCategory, Future<List<DeleteRequestItem>>> _lists = {};
  final Set<int> _busyIds = {};

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthService>();
    _categories = [
      for (final c in AssetCategory.values)
        if (auth.canApproveDelete(c)) c,
    ];
    _category = _categories.isEmpty ? null : _categories.first;
    _loadCounts();
  }

  VerificationService get _service => context.read<VerificationService>();

  /// Jumlah per kategori dihitung dari daftar yang sudah disaring server
  /// per wilayah (role_has_balai). `delete-request/pending-count` menghitung
  /// se-Indonesia, jadi tidak dipakai untuk akun verifikator wilayah.
  Future<void> _loadCounts() async {
    final counts = <AssetCategory, int>{};
    await Future.wait([
      for (final c in _categories)
        _listFor(c).then((items) => counts[c] = items.length).catchError((_) {
          // Kategori gagal dimuat: chip tampil tanpa angka.
          return 0;
        }),
    ]);
    if (mounted) setState(() => _counts = counts);
  }

  Future<List<DeleteRequestItem>> _listFor(AssetCategory c) =>
      _lists[c] ??= _service.deleteRequests(c);

  Future<void> _reload() async {
    final c = _category;
    if (c == null) return;
    setState(() => _lists.remove(c));
    await _loadCounts();
  }

  Future<String?> _askNote({
    required DeleteRequestItem item,
    required bool approve,
  }) {
    final controller = TextEditingController();
    String? error;
    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(
            approve ? 'Setujui Pengajuan Hapus' : 'Tolak Pengajuan Hapus',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Alasan dari operator',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textMuted,
                        ),
                      ),
                      Text(item.note ?? '(tidak ada keterangan)'),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  approve
                      ? 'Data akan dihapus setelah disetujui.'
                      : 'Keterangan alasan penolakan wajib diisi.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: approve ? AppColors.tidakAktif : AppColors.textMuted,
                    fontWeight: approve ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: controller,
                  minLines: 2,
                  maxLines: 5,
                  decoration: InputDecoration(
                    labelText: approve
                        ? 'Keterangan persetujuan (opsional)'
                        : 'Alasan penolakan',
                    errorText: error,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: approve
                    ? AppColors.tidakAktif
                    : AppColors.primary,
                minimumSize: compactButtonSize,
              ),
              onPressed: () {
                final text = controller.text.trim();
                if (!approve && text.isEmpty) {
                  setLocal(() => error = 'Alasan penolakan wajib diisi');
                  return;
                }
                Navigator.pop(ctx, text);
              },
              child: Text(approve ? 'Setujui & Hapus' : 'Tolak Pengajuan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _decide(DeleteRequestItem item, {required bool approve}) async {
    final note = await _askNote(item: item, approve: approve);
    if (note == null || !mounted) return;
    setState(() => _busyIds.add(item.id));
    try {
      if (approve) {
        await _service.approveDelete(item.category, item.id, note);
        if (!mounted) return;
        context.read<WaterAssetRepository>().removeAsset(
          '${item.category.name}-${item.id}',
        );
      } else {
        await _service.rejectDelete(item.category, item.id, note);
      }
      if (!mounted) return;
      await showSuccessOverlay(
        context,
        message: approve
            ? 'Pengajuan hapus disetujui, data telah dihapus'
            : 'Pengajuan hapus ditolak',
      );
      await _reload();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _busyIds.remove(item.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final category = _category;
    return Scaffold(
      appBar: AppBar(title: const Text('Pengajuan Hapus')),
      body: category == null
          ? const AppEmptyState(
              message:
                  'Akun ini tidak punya izin menyetujui hapus data.\n${AuthService.contactAdminHint}',
            )
          : Column(
              children: [
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final c in _categories) ...[
                        ChoiceChip(
                          label: Text(
                            _counts[c] == null
                                ? c.label
                                : '${c.label} (${_counts[c]})',
                          ),
                          selected: c == category,
                          onSelected: (_) => setState(() => _category = c),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _reload,
                    child: FutureBuilder<List<DeleteRequestItem>>(
                      future: _listFor(category),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        if (snapshot.hasError) {
                          return ListView(
                            children: [
                              const SizedBox(height: 80),
                              Center(child: Text('${snapshot.error}')),
                              Center(
                                child: TextButton(
                                  onPressed: _reload,
                                  child: const Text('Coba lagi'),
                                ),
                              ),
                            ],
                          );
                        }
                        final items = snapshot.data ?? const [];
                        if (items.isEmpty) {
                          return ListView(
                            children: const [
                              SizedBox(height: 60),
                              AppEmptyState(
                                compact: true,
                                message: 'Tidak ada pengajuan hapus',
                              ),
                            ],
                          );
                        }
                        return ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          itemCount: items.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, i) => _RequestCard(
                            item: items[i],
                            busy: _busyIds.contains(items[i].id),
                            onApprove: () => _decide(items[i], approve: true),
                            onReject: () => _decide(items[i], approve: false),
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

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.item,
    required this.busy,
    required this.onApprove,
    required this.onReject,
  });

  final DeleteRequestItem item;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final at = item.requestedAt?.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return Container(
      decoration: AppDecorations.card(),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(item.category.icon, color: item.category.color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.warningSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Menunggu Persetujuan',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFB45309),
                  ),
                ),
              ),
            ],
          ),
          if (item.kode != null || item.balai != null) ...[
            const SizedBox(height: 4),
            Text(
              [?item.kode, ?item.balai].join(' • '),
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            'Alasan: ${item.note ?? '(tidak ada keterangan)'}',
            style: const TextStyle(fontSize: 13),
          ),
          if (at != null)
            Text(
              'Diajukan ${two(at.day)}/${two(at.month)}/${at.year} '
              '${two(at.hour)}:${two(at.minute)}',
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textMuted,
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : onReject,
                  child: const Text('Tolak'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.tidakAktif,
                  ),
                  onPressed: busy ? null : onApprove,
                  child: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Setujui & Hapus'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_success_overlay.dart';
import '../../data/auth_service.dart';
import '../../data/verification_service.dart';
import '../../data/water_asset_repository.dart';
import '../../models/infra_quality.dart';
import '../../models/verification_chat.dart';
import '../../models/verification_files.dart';
import '../../models/water_asset.dart';

/// Tema aplikasi memberi FilledButton lebar minimum tak terbatas
/// (`Size.fromHeight`); di dalam Row/dialog tombol perlu ukuran sendiri.
const compactButtonSize = Size(64, 44);

/// Alasan cepat (sama dengan `src/utils/quickReasons.js` website).
const verificationQuickReasons = [
  ('Koordinat tidak valid', 'Koordinat lokasi tidak valid, mohon diperbaiki.'),
  ('Data kondisi kosong', 'Data kondisi belum diisi, mohon dilengkapi.'),
  ('Status operasi kosong', 'Status operasi belum diisi, mohon dilengkapi.'),
  (
    'Data tidak konsisten',
    'Status operasi dan kondisi tidak konsisten, mohon diperiksa kembali.',
  ),
  (
    'Data belum lengkap',
    'Beberapa data wajib belum diisi, mohon dilengkapi kembali.',
  ),
];

/// Layar verifikasi satu data (padanan FormVerify.vue website):
/// kelengkapan kolom wajib, anomali, percakapan verifikator ↔ operator,
/// lalu keputusan Setujui / Perlu Perbaikan.
class VerificationDetailScreen extends StatefulWidget {
  const VerificationDetailScreen({
    super.key,
    required this.asset,
    this.queue = const [],
  });

  final WaterAsset asset;

  /// Antrean (untuk "lanjut ke data berikutnya" setelah keputusan).
  final List<WaterAsset> queue;

  @override
  State<VerificationDetailScreen> createState() =>
      _VerificationDetailScreenState();
}

class _VerificationDetailScreenState extends State<VerificationDetailScreen> {
  final _draft = TextEditingController();
  final List<File> _attachments = [];

  Map<String, dynamic>? _record;
  String? _loadError;
  CompletenessReport? _completeness;
  String? _completenessError;

  /// Kolom wajib form (label & group) untuk menyusun pesan temuan.
  List<RequiredField> _fields = const [];
  List<Anomaly> _anomalies = const [];

  String _note = '';
  String _initialNote = '';
  List<ChatMessage> _messages = const [];
  int? _editingIndex;
  bool _busy = false;
  bool _noteError = false;

  WaterAsset get asset => widget.asset;
  AssetCategory get category => asset.category;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final service = context.read<VerificationService>();
    final id = VerificationService.rawId(asset);
    setState(() {
      _loadError = null;
      _record = null;
    });
    if (id == null) {
      setState(() => _loadError = 'Id data tidak valid.');
      return;
    }
    try {
      final record = await service.fetchRecord(category, id);
      if (!mounted) return;
      final note = '${record['verify_note'] ?? ''}';
      setState(() {
        _record = record;
        _note = note;
        _initialNote = note;
        _messages = parseVerificationChat(note);
        _anomalies = detectAnomalies(record, category);
      });
      try {
        final fields = await service.requiredFields(category);
        if (!mounted) return;
        setState(() {
          _fields = fields;
          _completeness = computeCompleteness(record, fields);
        });
      } catch (e) {
        if (mounted) setState(() => _completenessError = '$e');
      }
    } catch (e) {
      if (mounted) setState(() => _loadError = '$e');
    }
  }

  /// "Susun pesan dari temuan": isi kolom catatan dengan daftar anomali +
  /// kolom wajib kosong (sama dengan FormVerify.vue). Bila catatan sudah
  /// berisi, tanya dulu: ganti, tambahkan di bawahnya, atau batal.
  Future<void> _composeFindings() async {
    if (!hasFindings(_anomalies, _completeness)) return;
    final message = composeFindingsMessage(_anomalies, _completeness, _fields);
    var mode = 'replace';
    if (_draft.text.trim().isNotEmpty) {
      final picked = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Catatan sudah berisi'),
          content: const Text(
            'Ganti dengan pesan temuan, atau tambahkan di bawahnya?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'cancel'),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'append'),
              child: const Text('Tambahkan'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: compactButtonSize),
              onPressed: () => Navigator.pop(ctx, 'replace'),
              child: const Text('Ganti'),
            ),
          ],
        ),
      );
      if (picked == null || picked == 'cancel' || !mounted) return;
      mode = picked;
    }
    final text = mode == 'append'
        ? '${_draft.text.trim()}\n\n$message'
        : message;
    _draft.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() => _noteError = false);
  }

  // ---------------------------------------------------------------------------
  // Percakapan
  // ---------------------------------------------------------------------------

  AuthService get _auth => context.read<AuthService>();

  bool get _canEdit => _auth.canVerifyCategory(category);

  bool _canManage(ChatMessage m) => canManageChatMessage(
    m,
    actorRole: 'verifikator',
    isSuperadmin: _auth.isSuperadmin,
  );

  void _showError(Object e) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$e')));
  }

  Future<bool> _persist(List<Object> next, String success) async {
    final service = context.read<VerificationService>();
    final id = VerificationService.rawId(asset)!;
    final saved = await service.saveNote(category, id, next);
    if (!mounted) return true;
    setState(() {
      _note = saved;
      _messages = parseVerificationChat(saved);
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(success)));
    return true;
  }

  /// Mengirim draft (teks + gambar) sebagai pesan baru / menyimpan editan.
  Future<bool> _sendDraft({bool requireText = false}) async {
    final text = _draft.text.trim();
    final editing = _editingIndex;
    if (text.isEmpty && _attachments.isEmpty) {
      if (editing == null || _messages[editing].attachments.isEmpty) {
        setState(() => _noteError = requireText);
        return false;
      }
    }
    setState(() => _busy = true);
    try {
      if (editing != null) {
        final next = [
          for (var i = 0; i < _messages.length; i++)
            i == editing ? _messages[i].copyWith(text: text) : _messages[i],
        ];
        await _persist(next, 'Pesan verifikasi berhasil diperbarui');
        _cancelEditing();
        return true;
      }

      final service = context.read<VerificationService>();
      final id = VerificationService.rawId(asset)!;
      final uploaded = <ChatAttachment>[];
      for (final file in _attachments) {
        uploaded.add(await service.uploadAttachment(category, id, file));
      }
      await _persist([
        ..._messages,
        newVerifierMessage(text, attachments: uploaded),
      ], 'Percakapan verifikasi berhasil disimpan');
      _draft.clear();
      setState(() {
        _attachments.clear();
        _noteError = false;
      });
      return true;
    } catch (e) {
      _showError(e);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _startEditing(int index) {
    setState(() {
      _editingIndex = index;
      _draft.text = _messages[index].text;
      _attachments.clear();
      _noteError = false;
    });
  }

  void _cancelEditing() {
    if (!mounted) return;
    setState(() {
      _editingIndex = null;
      _draft.clear();
      _attachments.clear();
      _noteError = false;
    });
  }

  Future<void> _unsend(int index) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unsend pesan?'),
        content: const Text(
          'Pesan yang di-unsend akan hilang dari percakapan ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.tidakAktif,
              minimumSize: compactButtonSize,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, unsend'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final next = [
        for (var i = 0; i < _messages.length; i++)
          if (i != index) _messages[i],
      ];
      await _persist(next, 'Pesan verifikasi berhasil di-unsend');
      if (_editingIndex == index) {
        _cancelEditing();
      } else if (_editingIndex != null && _editingIndex! > index) {
        setState(() => _editingIndex = _editingIndex! - 1);
      }
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      setState(() => _attachments.add(File(picked.path)));
    } catch (_) {
      _showError('Gagal mengambil gambar.');
    }
  }

  // ---------------------------------------------------------------------------
  // Keputusan verifikasi
  // ---------------------------------------------------------------------------

  Future<void> _decide(String status) async {
    if (!_canEdit) {
      _showError('Status verifikasi hanya dapat diubah oleh verifikator.');
      return;
    }
    final normalized = VerificationService.normalizeVerifyStatus(status);

    if (_draft.text.trim().isNotEmpty || _attachments.isNotEmpty) {
      final appended = await _sendDraft();
      if (!appended || !mounted) return;
    }

    if (normalized == 'verifikasi ulang' && _note.trim().isEmpty) {
      setState(() => _noteError = true);
      _showError('Tulis catatan untuk operator sebelum meminta perbaikan.');
      return;
    }
    setState(() => _noteError = false);

    final hasNewNote = _note.trim() != _initialNote.trim();
    final findings = [
      if (_anomalies.isNotEmpty) '${_anomalies.length} anomali',
      if ((_completeness?.empty ?? 0) > 0)
        '${_completeness!.empty} kolom kosong',
    ];
    final warn = normalized == 'terverifikasi' && findings.isNotEmpty;
    final message = warn
        ? 'Masih ada ${findings.join(' dan ')}. Tetap setujui data ini?'
        : normalized == 'terverifikasi'
        ? (hasNewNote
              ? 'Yakin ingin menyetujui data ini sebagai terverifikasi + catatan?'
              : 'Yakin ingin menyetujui data ini?')
        : 'Yakin ingin mengirim data ini ke verifikasi ulang?';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(
          warn ? Icons.warning_amber_rounded : Icons.help_outline_rounded,
          color: warn ? AppColors.warning : AppColors.primary,
        ),
        content: Text(message, textAlign: TextAlign.center),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(warn ? 'Batal' : 'Tidak'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: compactButtonSize),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(warn ? 'Tetap setujui' : 'Ya'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    String? note = _note.trim().isEmpty ? null : _note.trim();
    if (normalized == 'terverifikasi' && _messages.isNotEmpty) {
      note = hasNewNote || isVerificationChatClosed(_messages)
          ? serializeVerificationChat(_messages)
          : serializeVerificationChat(closeVerificationChat(_messages));
    }

    setState(() => _busy = true);
    try {
      final service = context.read<VerificationService>();
      final repository = context.read<WaterAssetRepository>();
      final saved = await service.verify(
        category,
        VerificationService.rawId(asset)!,
        status: normalized,
        note: note,
      );
      repository.applyVerification(
        asset.id,
        verifyStatus: saved,
        verifyNoteCount: parseVerificationChat(note).length,
      );
      if (!mounted) return;
      await showSuccessOverlay(
        context,
        message: 'Status verifikasi berhasil diperbarui',
      );
      if (!mounted) return;
      _goNext();
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Lanjut ke data berikutnya di antrean (seperti "Opsi H" website).
  void _goNext() {
    final queue = widget.queue;
    final index = queue.indexWhere((a) => a.id == asset.id);
    if (index != -1 && index + 1 < queue.length) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) =>
              VerificationDetailScreen(asset: queue[index + 1], queue: queue),
        ),
      );
    } else {
      Navigator.of(context).pop(true);
    }
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final queue = widget.queue;
    final pos = queue.indexWhere((a) => a.id == asset.id);
    return Scaffold(
      appBar: AppBar(
        title: Text('Verifikasi ${category.label}'),
        actions: [
          if (pos != -1 && queue.length > 1)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text(
                  '${pos + 1}/${queue.length}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: _loadError != null
          ? _ErrorView(message: _loadError!, onRetry: _load)
          : _record == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                _HeaderCard(asset: asset, record: _record!),
                const SizedBox(height: 12),
                _CompletenessCard(
                  report: _completeness,
                  error: _completenessError,
                ),
                const SizedBox(height: 12),
                _AnomalyCard(anomalies: _anomalies),
                const SizedBox(height: 12),
                _AssetPhotosCard(
                  photos: assetPhotosOf(_record!, AuthService.baseUrl),
                  subtitle: category == AssetCategory.sumur
                      ? 'Dokumentasi visual sumur'
                      : 'Dokumentasi visual infrastruktur',
                ),
                if (category == AssetCategory.sumur) ...[
                  const SizedBox(height: 12),
                  _TechnicalFilesCard(
                    files: technicalFilesOf(_record!, AuthService.baseUrl),
                  ),
                ],
                const SizedBox(height: 12),
                _chatCard(),
              ],
            ),
      bottomNavigationBar: _record == null || !_canEdit
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _decide('perlu perbaikan'),
                        icon: const Icon(Icons.replay_rounded, size: 18),
                        label: const Text('Perlu Perbaikan'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFEF6C00),
                          side: const BorderSide(color: Color(0xFFEF6C00)),
                          minimumSize: const Size.fromHeight(48),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _decide('terverifikasi'),
                        icon: const Icon(Icons.verified_rounded, size: 18),
                        label: const Text('Setujui'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.aktif,
                          minimumSize: const Size.fromHeight(48),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _chatCard() {
    return _Section(
      icon: Icons.forum_rounded,
      title: 'Percakapan Verifikasi',
      trailing: isVerificationChatClosed(_messages)
          ? const _Pill(
              text: 'Selesai',
              color: AppColors.aktif,
              soft: AppColors.aktifSoft,
            )
          : null,
      children: [
        if (_messages.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Belum ada percakapan.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          ),
        for (var i = 0; i < _messages.length; i++)
          _MessageBubble(
            message: _messages[i],
            editing: _editingIndex == i,
            onEdit: _canEdit && _canManage(_messages[i]) && !_busy
                ? () => _startEditing(i)
                : null,
            onUnsend: _canEdit && _canManage(_messages[i]) && !_busy
                ? () => _unsend(i)
                : null,
          ),
        if (_canEdit) ...[
          const Divider(height: 24),
          // 5 infra memakai "Susun pesan dari temuan"; Alasan Cepat hanya
          // tampil bila daftar kolom wajib (formSetting) gagal dimuat.
          if (hasFindings(_anomalies, _completeness))
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                key: const ValueKey('compose-findings'),
                onPressed: _busy ? null : _composeFindings,
                icon: const Icon(Icons.content_paste_rounded, size: 16),
                label: Text.rich(
                  TextSpan(
                    text: 'Susun pesan dari temuan ',
                    children: [
                      TextSpan(
                        text: '(${findingsSummary(_anomalies, _completeness)})',
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                  style: const TextStyle(fontSize: 12.5),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.tidakAktif,
                  side: const BorderSide(color: AppColors.tidakAktif),
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          if (_completeness == null && _completenessError != null) ...[
            const Text(
              'Alasan Cepat',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (label, text) in verificationQuickReasons)
                  ActionChip(
                    label: Text(label, style: const TextStyle(fontSize: 12)),
                    onPressed: _busy
                        ? null
                        : () {
                            final cur = _draft.text;
                            _draft.text = cur.isEmpty ? text : '$cur\n$text';
                            setState(() => _noteError = false);
                          },
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _draft,
            minLines: 2,
            maxLines: 6,
            enabled: !_busy,
            decoration: InputDecoration(
              labelText: _editingIndex != null ? 'Ubah pesan' : 'Tulis Catatan',
              errorText: _noteError
                  ? 'Catatan wajib diisi untuk verifikasi ulang'
                  : null,
            ),
          ),
          if (_attachments.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 72,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _attachments.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) => Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.file(
                        _attachments[i],
                        width: 72,
                        height: 72,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      right: 0,
                      top: 0,
                      child: InkWell(
                        onTap: () => setState(() => _attachments.removeAt(i)),
                        child: const CircleAvatar(
                          radius: 11,
                          backgroundColor: Colors.black54,
                          child: Icon(
                            Icons.close,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              if (_editingIndex == null) ...[
                IconButton(
                  tooltip: 'Foto dari galeri',
                  onPressed: _busy
                      ? null
                      : () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.image_outlined),
                ),
                IconButton(
                  tooltip: 'Ambil foto',
                  onPressed: _busy
                      ? null
                      : () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                ),
              ] else
                TextButton(
                  onPressed: _busy ? null : _cancelEditing,
                  child: const Text('Batal ubah'),
                ),
              const Spacer(),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: compactButtonSize),
                onPressed: _busy ? null : () => _sendDraft(requireText: true),
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 18),
                label: Text(_editingIndex != null ? 'Simpan' : 'Kirim Pesan'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Widget pendukung
// -----------------------------------------------------------------------------

class _Section extends StatelessWidget {
  const _Section({
    super.key,
    required this.icon,
    required this.title,
    required this.children,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppDecorations.card(),
      padding: const EdgeInsets.all(14),
      // Material sendiri supaya ListTile/ExpansionTile di dalam kartu
      // berwarna tidak memicu peringatan "ink splashes may be invisible".
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.color, required this.soft});

  final String text;
  final Color color;
  final Color soft;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: soft,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: color,
      ),
    ),
  );
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.asset, required this.record});

  final WaterAsset asset;
  final Map<String, dynamic> record;

  @override
  Widget build(BuildContext context) {
    final status = '${record['verify_status'] ?? ''}'.trim();
    final kind = WaterAsset.verifyKindOf(status);
    final (color, soft) = switch (kind) {
      VerifyKind.verified => (AppColors.aktif, AppColors.aktifSoft),
      VerifyKind.reverify => (const Color(0xFFEF6C00), const Color(0xFFFBEEDF)),
      VerifyKind.unverified => (const Color(0xFF7B93A0), AppColors.surfaceAlt),
    };
    final balai =
        (record['balai'] is Map ? record['balai']['nama'] : null) ??
        asset.balai;
    return Container(
      decoration: AppDecorations.card(),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: asset.category.softColor,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(asset.category.icon, color: asset.category.color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if ((asset.kodeIntegrasi ?? '').isNotEmpty)
                  Text(
                    asset.kodeIntegrasi!,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                Text(
                  asset.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (balai != null)
                  Text(
                    '$balai',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                Text(
                  asset.alamat,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 8),
                _Pill(text: kind.label, color: color, soft: soft),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompletenessCard extends StatelessWidget {
  const _CompletenessCard({required this.report, required this.error});

  final CompletenessReport? report;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final r = report;
    if (r == null) {
      return _Section(
        icon: Icons.checklist_rounded,
        title: 'Kelengkapan Data Verifikasi',
        children: [
          if (error != null)
            Text(error!, style: const TextStyle(color: AppColors.textMuted))
          else
            const LinearProgressIndicator(),
        ],
      );
    }
    final color = switch (r.tier) {
      'good' => AppColors.aktif,
      'mid' => AppColors.warning,
      _ => AppColors.tidakAktif,
    };
    final groups = <String, List<RequiredField>>{};
    for (final f in r.missing) {
      groups.putIfAbsent(f.group, () => []).add(f);
    }
    return _Section(
      icon: Icons.checklist_rounded,
      title: 'Kelengkapan Data Verifikasi',
      trailing: Text(
        '${r.percentage}%',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: r.percentage / 100,
            minHeight: 8,
            color: color,
            backgroundColor: AppColors.surfaceAlt,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${r.withData} berisi data · ${r.placeholder} diisi "-" / "0" · '
          '${r.empty} kosong dari ${r.total} kolom',
          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
        if (r.missing.isNotEmpty)
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              title: Text(
                '${r.empty} kolom belum diisi',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.tidakAktif,
                ),
              ),
              children: [
                for (final entry in groups.entries) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 2),
                      child: Text(
                        entry.key,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                  for (final f in entry.value)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      leading: const Icon(
                        Icons.radio_button_unchecked,
                        size: 16,
                        color: AppColors.tidakAktif,
                      ),
                      title: Text(f.label),
                      subtitle: Text(mandatoryHint(f.kind)),
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _AnomalyCard extends StatelessWidget {
  const _AnomalyCard({required this.anomalies});

  final List<Anomaly> anomalies;

  @override
  Widget build(BuildContext context) {
    return _Section(
      icon: Icons.report_gmailerrorred_rounded,
      title: 'Anomali Data',
      trailing: anomalies.isEmpty
          ? const _Pill(
              text: 'Bersih',
              color: AppColors.aktif,
              soft: AppColors.aktifSoft,
            )
          : _Pill(
              text: '${anomalies.length} temuan',
              color: AppColors.tidakAktif,
              soft: AppColors.tidakAktifSoft,
            ),
      children: [
        if (anomalies.isEmpty)
          const Text(
            'Tidak ada anomali status/kondisi/koordinat.',
            style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
          ),
        for (final a in anomalies)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: a.severity == AnomalySeverity.red
                  ? AppColors.tidakAktifSoft
                  : AppColors.warningSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: a.severity == AnomalySeverity.red
                        ? AppColors.tidakAktif
                        : const Color(0xFFB45309),
                  ),
                ),
                const SizedBox(height: 2),
                Text(a.description, style: const TextStyle(fontSize: 12.5)),
              ],
            ),
          ),
      ],
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.editing,
    this.onEdit,
    this.onUnsend,
  });

  final ChatMessage message;
  final bool editing;
  final VoidCallback? onEdit;
  final VoidCallback? onUnsend;

  @override
  Widget build(BuildContext context) {
    if (message.isSeparator) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                '${message.text} · ${message.timestamp}',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            const Expanded(child: Divider()),
          ],
        ),
      );
    }
    final mine = message.role == 'verifikator';
    final bg = mine ? AppColors.accentBlueSoft : AppColors.surfaceAlt;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: editing
              ? Border.all(color: AppColors.accentBlue, width: 1.5)
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    '${message.label} · ${message.timestamp}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
                if (onEdit != null || onUnsend != null)
                  SizedBox(
                    height: 24,
                    width: 32,
                    child: PopupMenuButton<String>(
                      padding: EdgeInsets.zero,
                      iconSize: 18,
                      onSelected: (v) =>
                          v == 'edit' ? onEdit?.call() : onUnsend?.call(),
                      itemBuilder: (_) => [
                        if (onEdit != null)
                          const PopupMenuItem(
                            value: 'edit',
                            child: Text('Ubah'),
                          ),
                        if (onUnsend != null)
                          const PopupMenuItem(
                            value: 'unsend',
                            child: Text('Unsend'),
                          ),
                      ],
                    ),
                  )
                else
                  const SizedBox(width: 8),
              ],
            ),
            if (message.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 8, top: 2),
                child: Text(message.text),
              ),
            for (final a in message.attachments)
              Padding(
                padding: const EdgeInsets.only(top: 6, right: 8),
                child: GestureDetector(
                  onTap: () => _openImage(context, a),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      _absoluteUrl(a.url),
                      height: 140,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Text(
                        a.name,
                        style: const TextStyle(
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _absoluteUrl(String url) =>
      url.startsWith('http') ? url : '${AuthService.baseUrl}$url';

  void _openImage(BuildContext context, ChatAttachment a) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                child: Image.network(_absoluteUrl(a.url)),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: SafeArea(
                child: IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => _Pill(
    text: '$count',
    color: AppColors.accentBlue,
    soft: AppColors.accentBlueSoft,
  );
}

class _EmptyFiles extends StatelessWidget {
  const _EmptyFiles(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 12),
    decoration: BoxDecoration(
      color: AppColors.surfaceAlt,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 12.5,
        fontStyle: FontStyle.italic,
        color: AppColors.textMuted,
      ),
    ),
  );
}

class _FileSubtitle extends StatelessWidget {
  const _FileSubtitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
    ),
  );
}

/// Kartu "Aset Foto" (sama dengan FormVerify.vue): `images` +
/// `grouped_files.aset_foto`. Ketuk foto untuk melihat layar penuh.
class _AssetPhotosCard extends StatelessWidget {
  const _AssetPhotosCard({required this.photos, required this.subtitle});

  final List<VerificationFile> photos;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return _Section(
      key: const ValueKey('asset-photos-card'),
      icon: Icons.photo_library_outlined,
      title: 'Aset Foto',
      trailing: _CountBadge(photos.length),
      children: [
        _FileSubtitle(subtitle),
        if (photos.isEmpty)
          const _EmptyFiles('Belum ada aset foto.')
        else
          SizedBox(
            height: 110,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: photos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) => GestureDetector(
                onTap: () => _openGallery(context, photos, i),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    photos[i].previewUrl,
                    width: 140,
                    height: 110,
                    fit: BoxFit.cover,
                    loadingBuilder: (_, child, progress) => progress == null
                        ? child
                        : Container(
                            width: 140,
                            color: AppColors.surfaceAlt,
                            alignment: Alignment.center,
                            child: const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                    errorBuilder: (_, _, _) => Container(
                      width: 140,
                      color: AppColors.surfaceAlt,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(8),
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.broken_image_outlined,
                            color: AppColors.textMuted,
                          ),
                          SizedBox(height: 4),
                          Text(
                            'File foto tidak ditemukan di server',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Galeri layar penuh (geser kiri/kanan, cubit untuk zoom).
void _openGallery(
  BuildContext context,
  List<VerificationFile> photos,
  int initial,
) {
  showDialog<void>(
    context: context,
    builder: (ctx) {
      final index = ValueNotifier(initial);
      return Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            PageView.builder(
              controller: PageController(initialPage: initial),
              itemCount: photos.length,
              onPageChanged: (i) => index.value = i,
              itemBuilder: (_, i) => InteractiveViewer(
                child: Center(
                  child: Image.network(
                    photos[i].url,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.broken_image_outlined,
                      color: Colors.white54,
                      size: 48,
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: ValueListenableBuilder<int>(
                        valueListenable: index,
                        builder: (_, i, _) => Text(
                          '${i + 1}/${photos.length}'
                          '${photos[i].name.isEmpty ? '' : ' · ${photos[i].name}'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Kartu "Data Teknis Sumur": hanya `grouped_files.data_teknis_sumur`.
/// Gambar dibuka di aplikasi, PDF/dokumen lain dibuka di aplikasi luar.
class _TechnicalFilesCard extends StatelessWidget {
  const _TechnicalFilesCard({required this.files});

  final List<VerificationFile> files;

  Future<void> _open(BuildContext context, VerificationFile f) async {
    if (f.isImage) {
      _openGallery(context, [f], 0);
      return;
    }
    final uri = Uri.tryParse(f.url);
    final ok =
        uri != null &&
        await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dokumen tidak dapat dibuka.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return _Section(
      key: const ValueKey('technical-files-card'),
      icon: Icons.description_outlined,
      title: 'Data Teknis Sumur',
      trailing: _CountBadge(files.length),
      children: [
        const _FileSubtitle('Dokumen teknis pendukung'),
        if (files.isEmpty)
          const _EmptyFiles('Belum ada dokumen data teknis sumur.')
        else
          for (final f in files)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              elevation: 0,
              color: AppColors.surfaceAlt,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListTile(
                dense: true,
                leading: Icon(
                  f.isImage
                      ? Icons.image_outlined
                      : f.isPdf
                      ? Icons.picture_as_pdf_outlined
                      : Icons.insert_drive_file_outlined,
                  color: f.isPdf ? AppColors.tidakAktif : AppColors.primary,
                ),
                title: Text(
                  f.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text('Data Teknis Sumur • ${f.meta}'),
                trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                onTap: () => _open(context, f),
              ),
            ),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            size: 40,
            color: AppColors.textMuted,
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: compactButtonSize),
            onPressed: onRetry,
            child: const Text('Coba lagi'),
          ),
        ],
      ),
    ),
  );
}

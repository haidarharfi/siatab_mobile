import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../intake_sungai/operator_doc.dart';
import '../intake_sungai/widgets/operator_theme.dart';

/// Menjalankan aksi picker lalu menampilkan pesan hasilnya sebagai SnackBar.
Future<void> runPick(
  BuildContext context,
  Future<String> Function() pick,
) async {
  final message = await pick();
  if (context.mounted) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

/// Satu kartu kategori dokumentasi: tombol aksi sesuai jenis + grid
/// thumbnail foto + baris berkas + hapus. Netral terang/gelap.
class DocCategorySection extends StatelessWidget {
  const DocCategorySection({
    super.key,
    required this.kategori,
    required this.icon,
    required this.docs,
    required this.onDelete,
    this.onPickFoto,
    this.onPickVideo,
    this.onPickGeojson,
    this.onPickFile,
  });

  final String kategori;
  final IconData icon;
  final List<OperatorDoc> docs;
  final void Function(String id) onDelete;
  final void Function(ImageSource source)? onPickFoto;
  final VoidCallback? onPickVideo;
  final VoidCallback? onPickGeojson;
  final VoidCallback? onPickFile;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: dark ? OpDark.cardAlt : const Color(0xFFF6F9FB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: dark ? OpDark.border : const Color(0xFFE4EBEF),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [OpDark.gradientStart, OpDark.primaryDeep],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kategori,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: dark ? OpDark.textMain : const Color(0xFF10262E),
                      ),
                    ),
                    Text(
                      docs.isEmpty
                          ? 'Belum ada berkas'
                          : '${docs.length} berkas',
                      style: TextStyle(
                        fontSize: 12,
                        color: dark
                            ? OpDark.textMuted
                            : const Color(0xFF7B93A0),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (onPickFoto != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _PickButton(
                    icon: Icons.photo_camera_outlined,
                    label: 'Kamera',
                    onTap: () => onPickFoto!(ImageSource.camera),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _PickButton(
                    icon: Icons.photo_library_outlined,
                    label: 'Galeri',
                    onTap: () => onPickFoto!(ImageSource.gallery),
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: _PickButton(
                icon: Icons.add_rounded,
                label: kategori == 'GeoJSON'
                    ? 'Pilih GeoJSON / KML'
                    : 'Tambah Berkas',
                onTap: onPickVideo ?? onPickGeojson ?? onPickFile ?? () {},
              ),
            ),
          ],
          if (docs.any((d) => d.isImage)) ...[
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: docs.where((d) => d.isImage).length,
              itemBuilder: (context, i) {
                final doc = docs.where((d) => d.isImage).elementAt(i);
                return _PhotoThumb(doc: doc, onDelete: () => onDelete(doc.id));
              },
            ),
          ],
          for (final doc in docs.where((d) => !d.isImage)) ...[
            const SizedBox(height: 8),
            _FileRow(doc: doc, onDelete: () => onDelete(doc.id)),
          ],
        ],
      ),
    );
  }
}

class _PickButton extends StatelessWidget {
  const _PickButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 17),
      label: Text(label, style: const TextStyle(fontSize: 12.5)),
      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
    );
  }
}

class _PhotoThumb extends StatelessWidget {
  const _PhotoThumb({required this.doc, required this.onDelete});

  final OperatorDoc doc;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox.expand(
            child: Image.file(
              File(doc.path),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                color: const Color(0xFFEFF4F7),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.broken_image_outlined,
                  size: 18,
                  color: Color(0xFF7B93A0),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: 4,
          top: 4,
          child: GestureDetector(
            onTap: onDelete,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                color: Colors.black54,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.close_rounded,
                size: 14,
                color: Colors.white,
              ),
            ),
          ),
        ),
        Positioned(
          left: 4,
          bottom: 4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              'WM',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: OpDark.accent,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({required this.doc, required this.onDelete});

  final OperatorDoc doc;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: dark ? OpDark.card : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: dark ? OpDark.border : const Color(0xFFE4EBEF),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.insert_drive_file_outlined,
            size: 20,
            color: OpDark.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  doc.nama,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: dark ? OpDark.textMain : const Color(0xFF10262E),
                  ),
                ),
                if (doc.ukuranLabel.isNotEmpty)
                  Text(
                    doc.ukuranLabel,
                    style: TextStyle(
                      fontSize: 11,
                      color: dark ? OpDark.textMuted : const Color(0xFF7B93A0),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(
              Icons.delete_outline_rounded,
              size: 19,
              color: OpDark.danger,
            ),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

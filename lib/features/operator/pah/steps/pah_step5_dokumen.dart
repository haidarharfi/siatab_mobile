import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/form_design.dart';
import '../../shared/doc_section.dart';
import '../pah_form_provider.dart';

/// PAH Tab 5: Info lain + upload (foto watermark, thumbnail, simpan lokal).
class PahStep5Dokumen extends StatelessWidget {
  const PahStep5Dokumen({super.key});

  static const _docIcons = {
    'Aset Foto': Icons.photo_camera_outlined,
    'Aset Video': Icons.videocam_outlined,
    'GeoJSON': Icons.map_outlined,
    'Detail Sebelum Rehab': Icons.history_rounded,
    'Detail Item Rehab': Icons.handyman_outlined,
    'Media Lain': Icons.attach_file_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final form = context.watch<PahFormProvider>();
    return Column(
      children: [
        OpSectionCard(
          title: 'Info Lain',
          icon: Icons.more_horiz_rounded,
          accent: FormDesign.pah,
          children: [
            OpTextField(label: 'Instansi Pembangun', controller: form.instansi),
            OpDropdown(
              label: 'Sumber Pendanaan',
              items: PahCommon.dana,
              value: form.sumberDana,
              onChanged: (v) => form.setDropdown(() => form.sumberDana = v),
            ),
            OpTextField(
              label: 'Kode BMN',
              controller: form.kodeBmn,
              required: true,
            ),
            OpDropdown(
              label: 'Di OP kan Oleh',
              items: PahCommon.opOleh,
              value: form.diopkanOleh,
              onChanged: (v) => form.setDropdown(() => form.diopkanOleh = v),
            ),
            OpDropdown(
              label: 'Status Serah Terima Kelola',
              items: PahCommon.serah,
              value: form.serahTerima,
              onChanged: (v) => form.setDropdown(() => form.serahTerima = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'File & Dokumentasi',
          subtitle:
              '${form.dokumenKategoriTerisi}/${form.dokumen.length} kategori terisi • ${form.dokumenTotal} berkas • tersimpan di HP',
          icon: Icons.folder_copy_outlined,
          accent: FormDesign.pah,
          children: [
            if (form.dokumenLoading)
              const Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Memproses berkas + watermark...',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            for (final kategori in form.dokumen.keys)
              DocCategorySection(
                kategori: kategori,
                icon: _docIcons[kategori] ?? Icons.folder_outlined,
                docs: form.dokumen[kategori] ?? const [],
                onPickFoto: kategori == 'Aset Foto'
                    ? (src) => runPick(
                        context,
                        () => context.read<PahFormProvider>().tambahFoto(src),
                      )
                    : null,
                onPickVideo: kategori == 'Aset Video'
                    ? () => runPick(
                        context,
                        () => context.read<PahFormProvider>().tambahVideo(),
                      )
                    : null,
                onPickGeojson: kategori == 'GeoJSON'
                    ? () => runPick(
                        context,
                        () => context.read<PahFormProvider>().tambahGeojson(),
                      )
                    : null,
                onPickFile:
                    (kategori != 'Aset Foto' &&
                        kategori != 'Aset Video' &&
                        kategori != 'GeoJSON')
                    ? () => runPick(
                        context,
                        () => context.read<PahFormProvider>().tambahBerkas(
                          kategori,
                        ),
                      )
                    : null,
                onDelete: (id) => form.hapusDokumen(kategori, id),
              ),
          ],
        ),
      ],
    );
  }
}

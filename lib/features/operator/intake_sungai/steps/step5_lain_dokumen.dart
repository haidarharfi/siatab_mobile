import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../shared/doc_section.dart';
import '../intake_form_provider.dart';
import '../../shared/form_design.dart';
import '../widgets/op_fields.dart';

/// Langkah 5: Info lain + dokumentasi (file asli tersimpan lokal di HP,
/// foto otomatis watermark tanggal & koordinat, belum upload server).
class Step5LainDokumen extends StatelessWidget {
  const Step5LainDokumen({super.key});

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
    final form = context.watch<IntakeFormProvider>();
    return Column(
      children: [
        OpSectionCard(
          title: 'Info Lain',
          icon: Icons.more_horiz_rounded,
          accent: FormDesign.intakeSungai,
          children: [
            OpTextField(
              label: 'Instansi Pembangun',
              controller: form.instansiPembangun,
            ),
            OpTextField(label: 'Kode BMN', controller: form.kodeBmn),
            OpDropdown(
              label: 'Sumber Pendanaan',
              items: IntakeOptions.sumberDana,
              value: form.sumberPendanaan,
              onChanged: (v) =>
                  form.setDropdown(() => form.sumberPendanaan = v),
            ),
            OpDropdown(
              label: 'Dioperasikan Oleh',
              items: IntakeOptions.diopkanOleh,
              value: form.diopkanOleh,
              onChanged: (v) => form.setDropdown(() => form.diopkanOleh = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'File & Dokumentasi',
          subtitle:
              '${form.dokumenKategoriTerisi}/${form.dokumen.length} kategori terisi • ${form.dokumenTotal} berkas • tersimpan di HP',
          icon: Icons.folder_copy_outlined,
          accent: FormDesign.intakeSungai,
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
                        () =>
                            context.read<IntakeFormProvider>().tambahFoto(src),
                      )
                    : null,
                onPickVideo: kategori == 'Aset Video'
                    ? () => runPick(
                        context,
                        () => context.read<IntakeFormProvider>().tambahVideo(),
                      )
                    : null,
                onPickGeojson: kategori == 'GeoJSON'
                    ? () => runPick(
                        context,
                        () =>
                            context.read<IntakeFormProvider>().tambahGeojson(),
                      )
                    : null,
                onPickFile:
                    (kategori != 'Aset Foto' &&
                        kategori != 'Aset Video' &&
                        kategori != 'GeoJSON')
                    ? () => runPick(
                        context,
                        () => context.read<IntakeFormProvider>().tambahBerkas(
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

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/form_design.dart';
import '../../shared/doc_section.dart';
import '../mata_air_form_provider.dart';

/// Mata Air Tab 5: Info lain + parameter kualitas air + dokumentasi.
class MataAirStep5Lain extends StatelessWidget {
  const MataAirStep5Lain({super.key});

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
    final form = context.watch<MataAirFormProvider>();
    const dec = TextInputType.numberWithOptions(decimal: true);
    return Column(
      children: [
        OpSectionCard(
          title: 'Informasi Tambahan',
          icon: Icons.more_horiz_rounded,
          accent: FormDesign.mataAir,
          children: [
            OpTextField(
              label: 'Litologi',
              controller: form.litologi,
              hint: 'Jenis batuan/geologi',
            ),
            OpTextField(label: 'Instansi Pembangun', controller: form.instansi),
            OpDropdown(
              label: 'Sumber Pendanaan',
              items: MataAirOptions.sumberDana,
              value: form.sumberDana,
              onChanged: (v) => form.setDropdown(() => form.sumberDana = v),
            ),
            OpTextField(label: 'Kode BMN', controller: form.kodeBmn),
            OpDropdown(
              label: 'Di OP Kan Oleh',
              items: MataAirCommon.opOleh,
              value: form.diopkanOleh,
              onChanged: (v) => form.setDropdown(() => form.diopkanOleh = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Parameter Kualitas Air',
          icon: Icons.science_outlined,
          accent: FormDesign.mataAir,
          children: [
            OpDropdown(
              label: 'Baku Mutu Air',
              items: MataAirOptions.bakuMutu,
              value: form.bakuMutu,
              onChanged: (v) => form.setDropdown(() => form.bakuMutu = v),
            ),
            OpTextField(
              label: 'pH',
              controller: form.ph,
              keyboardType: dec,
              hint: 'Normal 6,5 – 8,5',
            ),
            OpTextField(
              label: 'Temperatur (°C)',
              controller: form.temperatur,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'TDS (mg/L)',
              controller: form.tds,
              keyboardType: dec,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'File & Dokumentasi',
          subtitle:
              '${form.dokumenKategoriTerisi}/${form.dokumen.length} kategori • ${form.dokumenTotal} berkas • maks 5 MB/item • tersimpan di HP',
          icon: Icons.folder_copy_outlined,
          accent: FormDesign.mataAir,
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
                            context.read<MataAirFormProvider>().tambahFoto(src),
                      )
                    : null,
                onPickVideo: kategori == 'Aset Video'
                    ? () => runPick(
                        context,
                        () => context.read<MataAirFormProvider>().tambahVideo(),
                      )
                    : null,
                onPickGeojson: kategori == 'GeoJSON'
                    ? () => runPick(
                        context,
                        () =>
                            context.read<MataAirFormProvider>().tambahGeojson(),
                      )
                    : null,
                onPickFile:
                    (kategori != 'Aset Foto' &&
                        kategori != 'Aset Video' &&
                        kategori != 'GeoJSON')
                    ? () => runPick(
                        context,
                        () => context.read<MataAirFormProvider>().tambahBerkas(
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

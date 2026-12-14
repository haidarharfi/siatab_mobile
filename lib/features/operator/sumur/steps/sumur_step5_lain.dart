import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/form_design.dart';
import '../../shared/doc_section.dart';
import '../sumur_form_provider.dart';

/// Sumur Tab 5: Kualitas air + hidraulik akuifer + muka air + info + dokumen.
class SumurStep5Lain extends StatelessWidget {
  const SumurStep5Lain({super.key});

  static const _docIcons = {
    'Aset Foto': Icons.photo_camera_outlined,
    'Aset Video': Icons.videocam_outlined,
    'Logbor': Icons.layers_outlined,
    'Skema Bangunan': Icons.architecture_outlined,
    'Skema Irigasi': Icons.spa_outlined,
    'Geojson': Icons.map_outlined,
    'Media Lain': Icons.attach_file_rounded,
    'Detail Sebelum Rehab': Icons.history_rounded,
    'Detail Item Rehab': Icons.handyman_outlined,
    'Data Teknis Sumur': Icons.description_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final form = context.watch<SumurFormProvider>();
    const dec = TextInputType.numberWithOptions(decimal: true);
    return Column(
      children: [
        OpSectionCard(
          title: 'Parameter Kualitas Air',
          icon: Icons.science_outlined,
          accent: FormDesign.sumur,
          children: [
            OpDropdown(
              label: 'Baku Mutu Air',
              items: const ['Kelas I', 'Kelas II', 'Kelas III', 'Kelas IV'],
              value: form.bakuMutu,
              onChanged: (v) => form.setDropdown(() => form.bakuMutu = v),
            ),
            OpTextField(
              label: 'pH',
              controller: form.ph,
              keyboardType: dec,
              hint: 'cth: 7.20',
            ),
            OpTextField(
              label: 'Temperatur (°C)',
              controller: form.temperatur,
              keyboardType: dec,
              hint: 'cth: 28.5',
            ),
            OpTextField(
              label: 'TDS (ppm)',
              controller: form.tds,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Salinitas (mg/L)',
              controller: form.salinitas,
              keyboardType: dec,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Parameter Hidraulik Akuifer',
          subtitle: 'Dari laporan desain',
          icon: Icons.waves_rounded,
          accent: FormDesign.sumur,
          children: [
            OpTextField(
              label: 'Konduktivitas Hidrolik (m²/dt)',
              controller: form.konduktivitas,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Nilai Storativitas (S)',
              controller: form.storativitas,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Nilai Transmisivitas (m²/dt)',
              controller: form.transmisivitas,
              keyboardType: dec,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Parameter Muka Air',
          icon: Icons.height_rounded,
          accent: FormDesign.sumur,
          children: [
            OpTextField(
              label: 'Static Water Level / SWL (m)',
              controller: form.swl,
              keyboardType: dec,
              hint: 'Muka air statis',
            ),
            OpTextField(
              label: 'Dynamic Water Level / DWL (m)',
              controller: form.dwl,
              keyboardType: dec,
              hint: 'Muka air saat pemompaan',
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Informasi Tambahan',
          icon: Icons.more_horiz_rounded,
          accent: FormDesign.sumur,
          children: [
            OpTextField(label: 'Instansi Pembangun', controller: form.instansi),
            OpDropdown(
              label: 'Sumber Pendanaan',
              items: SumurCommon.dana,
              value: form.sumberDana,
              onChanged: (v) => form.setDropdown(() => form.sumberDana = v),
            ),
            OpTextField(label: 'Kode BMN', controller: form.kodeBmn),
            OpDropdown(
              label: 'Di OP Kan Oleh',
              items: SumurCommon.opOleh,
              value: form.diopkanOleh,
              onChanged: (v) => form.setDropdown(() => form.diopkanOleh = v),
            ),
            OpDropdown(
              label: 'Status Serah Terima Kelola',
              items: SumurCommon.serah,
              value: form.serahTerima,
              onChanged: (v) => form.setDropdown(() => form.serahTerima = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'File & Dokumentasi',
          subtitle:
              '${form.dokumenKategoriTerisi}/${form.dokumen.length} kategori • ${form.dokumenTotal} berkas • maks 5 MB/item • tersimpan di HP',
          icon: Icons.folder_copy_outlined,
          accent: FormDesign.sumur,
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
                onPickFoto: SumurFormProvider.isFotoKategori(kategori)
                    ? (src) => runPick(
                        context,
                        () => context.read<SumurFormProvider>().tambahFoto(
                          src,
                          kategori: kategori,
                        ),
                      )
                    : null,
                onPickVideo: SumurFormProvider.isVideoKategori(kategori)
                    ? () => runPick(
                        context,
                        () => context.read<SumurFormProvider>().tambahVideo(
                          kategori: kategori,
                        ),
                      )
                    : null,
                onPickGeojson: SumurFormProvider.isGeojsonKategori(kategori)
                    ? () => runPick(
                        context,
                        () => context.read<SumurFormProvider>().tambahGeojson(
                          kategori: kategori,
                        ),
                      )
                    : null,
                onPickFile:
                    (!SumurFormProvider.isFotoKategori(kategori) &&
                        !SumurFormProvider.isVideoKategori(kategori) &&
                        !SumurFormProvider.isGeojsonKategori(kategori))
                    ? () => runPick(
                        context,
                        () => context.read<SumurFormProvider>().tambahBerkas(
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

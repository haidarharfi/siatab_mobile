import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/form_design.dart';
import '../../shared/doc_section.dart';
import '../embung_form_provider.dart';

/// Embung Tab 4: Konstruksi & Dokumentasi (11 kategori, maks 20 MB/item).
class EmbungStep4Konstruksi extends StatelessWidget {
  const EmbungStep4Konstruksi({super.key});

  static const _docIcons = {
    'Foto Profil Aset': Icons.account_box_outlined,
    'Video Pendek Aset': Icons.videocam_outlined,
    'Plang Nama': Icons.signpost_outlined,
    'Prasasti Peresmian': Icons.workspace_premium_outlined,
    'Gambar Penampang': Icons.architecture_outlined,
    'Gambar Detail Inlet': Icons.login_rounded,
    'Gambar Bangunan Pengambilan': Icons.water_rounded,
    'Gambar Tampak Depan / Samping': Icons.photo_outlined,
    'Aset Foto': Icons.photo_camera_outlined,
    'Aset Video': Icons.movie_outlined,
    'As Built Drawing': Icons.description_outlined,
  };

  Future<void> _pilihTanggal(
    BuildContext context,
    DateTime? awal,
    void Function(DateTime) onPick,
  ) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: awal ?? DateTime.now(),
      firstDate: DateTime(1980),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (picked != null) onPick(picked);
  }

  @override
  Widget build(BuildContext context) {
    final form = context.watch<EmbungFormProvider>();
    return Column(
      children: [
        OpSectionCard(
          title: 'Konstruksi',
          icon: Icons.construction_outlined,
          accent: FormDesign.embung,
          children: [
            OpTextField(
              label: 'Konsultan Desain',
              controller: form.konsultanDesain,
            ),
            OpTextField(
              label: 'Tanggal Desain',
              readOnly: true,
              controller: form.tglDesainLabel,
              hint: 'Pilih tanggal',
              suffix: const Icon(Icons.calendar_month_outlined, size: 20),
              onTap: () =>
                  _pilihTanggal(context, form.tglDesain, form.setTglDesain),
            ),
            OpTextField(
              label: 'Pelaksanaan Desain',
              controller: form.pelaksanaDesain,
            ),
            OpTextField(
              label: 'Konsultan Supervisi',
              controller: form.supervisi,
            ),
            OpTextField(label: 'Kontraktor', controller: form.kontraktor),
            OpTextField(
              label: 'Biaya (Rp)',
              controller: form.biaya,
              keyboardType: TextInputType.number,
              hint: 'cth: 2500000000',
            ),
            OpTextField(
              label: 'Tanggal Masa Pelaksanaan',
              readOnly: true,
              controller: form.tglPelaksanaanLabel,
              hint: 'Pilih tanggal',
              suffix: const Icon(Icons.calendar_month_outlined, size: 20),
              onTap: () => _pilihTanggal(
                context,
                form.tglPelaksanaan,
                form.setTglPelaksanaan,
              ),
            ),
            OpTextField(
              label: 'Tanggal Konstruksi',
              readOnly: true,
              controller: form.tglKonstruksiLabel,
              hint: 'Pilih tanggal',
              suffix: const Icon(Icons.calendar_month_outlined, size: 20),
              onTap: () => _pilihTanggal(
                context,
                form.tglKonstruksi,
                form.setTglKonstruksi,
              ),
            ),
            OpTextField(
              label: 'Tanggal Peresmian',
              readOnly: true,
              controller: form.tglPeresmianLabel,
              hint: 'Pilih tanggal',
              suffix: const Icon(Icons.calendar_month_outlined, size: 20),
              onTap: () => _pilihTanggal(
                context,
                form.tglPeresmian,
                form.setTglPeresmian,
              ),
            ),
            OpTextField(
              label: 'Tahun Rehab Terakhir',
              controller: form.tahunRehab,
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'File & Dokumentasi',
          subtitle:
              '${form.dokumenKategoriTerisi}/${form.dokumen.length} kategori • ${form.dokumenTotal} berkas • maks 20 MB/item • tersimpan di HP',
          icon: Icons.folder_copy_outlined,
          accent: FormDesign.embung,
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
                onPickFoto: EmbungFormProvider.isFotoKategori(kategori)
                    ? (src) => runPick(
                        context,
                        () => context.read<EmbungFormProvider>().tambahFoto(
                          src,
                          kategori: kategori,
                        ),
                      )
                    : null,
                onPickVideo: EmbungFormProvider.isVideoKategori(kategori)
                    ? () => runPick(
                        context,
                        () => context.read<EmbungFormProvider>().tambahVideo(
                          kategori: kategori,
                        ),
                      )
                    : null,
                onPickFile:
                    (!EmbungFormProvider.isFotoKategori(kategori) &&
                        !EmbungFormProvider.isVideoKategori(kategori))
                    ? () => runPick(
                        context,
                        () => context.read<EmbungFormProvider>().tambahBerkas(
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

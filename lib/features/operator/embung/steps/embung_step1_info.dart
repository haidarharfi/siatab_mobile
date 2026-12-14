import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/field_info.dart';
import '../../shared/form_design.dart';
import '../../intake_sungai/widgets/op_gps_kondisi.dart';
import '../embung_form_provider.dart';

/// Embung Tab 1: Info Dasar (putih, aksen navy/oranye).
class EmbungStep1Info extends StatelessWidget {
  const EmbungStep1Info({super.key});

  Future<void> _pilihTanggal(
    BuildContext context,
    EmbungFormProvider form,
  ) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: form.tglMulaiOperasi ?? DateTime.now(),
      firstDate: DateTime(1980),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) form.setTglOperasi(picked);
  }

  @override
  Widget build(BuildContext context) {
    final form = context.watch<EmbungFormProvider>();
    return Column(
      children: [
        OpSectionCard(
          title: 'Informasi Dasar',
          icon: Icons.info_outline_rounded,
          accent: FormDesign.embung,
          children: [
            OpTextField(
              label: 'Kode Integrasi',
              controller: form.kodeIntegrasi,
              readOnly: true,
            ),
            OpTextField(
              label: 'Nama Infrastruktur',
              controller: form.namaInfrastruktur,
              required: true,
            ),
            OpTextField(label: 'Kode BMN', controller: form.kodeBmn),
            OpDropdown(
              label: 'Status Bangunan',
              items: EmbungOptions.statusBangunan,
              value: form.statusBangunan,
              onChanged: (v) => form.setDropdown(() => form.statusBangunan = v),
            ),
            OpTextField(
              label: 'Tahun Mulai Pembangunan',
              controller: form.tahunMulai,
              keyboardType: TextInputType.number,
              hint: 'cth: 2019',
            ),
            OpTextField(
              label: 'Tahun Selesai Pembangunan',
              controller: form.tahunSelesai,
              keyboardType: TextInputType.number,
            ),
            OpDropdown(
              label: 'Status Operasi',
              items: EmbungCommon.statusOperasi,
              value: form.statusOperasi,
              onChanged: (v) => form.setDropdown(() => form.statusOperasi = v),
            ),
            OpDropdown(
              label: 'Status Infrastruktur (Kondisi)',
              items: EmbungOptions.statusBangunan,
              value: form.statusKondisi,
              onChanged: (v) => form.setDropdown(() => form.statusKondisi = v),
            ),
            OpDropdown(
              label: 'Status Pemeliharaan',
              items: const ['Rutin', 'Berkala', 'Belum Pernah'],
              value: form.statusPemeliharaan,
              onChanged: (v) =>
                  form.setDropdown(() => form.statusPemeliharaan = v),
            ),
            OpDropdown(
              label: 'Di OP Kan Oleh',
              items: EmbungCommon.opOleh,
              value: form.diopkanOleh,
              onChanged: (v) => form.setDropdown(() => form.diopkanOleh = v),
            ),
            OpTextField(
              label: 'Tanggal Mulai Beroperasi',
              readOnly: true,
              controller: form.tglOperasiLabel,
              hint: 'Pilih tanggal',
              suffix: const Icon(Icons.calendar_month_outlined, size: 20),
              onTap: () => _pilihTanggal(context, form),
            ),
            OpDropdown(
              label: 'Tagging Project',
              items: EmbungCommon.tagging,
              value: form.taggingProject,
              info: FieldInfo.taggingProject,
              onChanged: (v) => form.setDropdown(() => form.taggingProject = v),
            ),
            OpTextField(
              label: 'Deskripsi Aset',
              controller: form.deskripsiAset,
              maxLines: 3,
              hint: 'Riwayat fisik embung',
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Koordinat & Peta Lokasi',
          icon: Icons.map_outlined,
          accent: FormDesign.embung,
          children: [
            OpGpsField(
              latController: form.lat,
              lngController: form.lng,
              elevController: form.elevasi,
              onChanged: () => form.setDropdown(() {}),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Balai & Wilayah Sungai',
          icon: Icons.account_tree_outlined,
          accent: FormDesign.embung,
          children: [
            OpDropdown(
              label: 'Balai',
              items: form.balaiLocked ? [form.namaBalai!] : EmbungCommon.balai,
              value: form.namaBalai,
              enabled: !form.balaiLocked,
              onChanged: (v) => form.setDropdown(() => form.namaBalai = v),
            ),
            OpDropdown(
              label: 'Wilayah Sungai',
              items: EmbungCommon.ws,
              value: form.namaWs,
              onChanged: (v) => form.setDropdown(() => form.namaWs = v),
            ),
            OpDropdown(
              label: 'Daerah Aliran Sungai (DAS)',
              items: EmbungCommon.das,
              value: form.namaDas,
              onChanged: (v) => form.setDropdown(() => form.namaDas = v),
            ),
            OpDropdown(
              label: 'Kewenangan',
              items: EmbungCommon.kewenangan,
              value: form.kewenangan,
              onChanged: (v) => form.setDropdown(() => form.kewenangan = v),
            ),
            OpDropdown(
              label: 'Lintas Kewenangan',
              items: EmbungCommon.lintas,
              value: form.lintasKewenangan,
              onChanged: (v) =>
                  form.setDropdown(() => form.lintasKewenangan = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Lokasi Administratif',
          subtitle: 'Dropdown dummy untuk preview',
          icon: Icons.location_city_outlined,
          accent: FormDesign.embung,
          children: [
            OpDropdown(
              label: 'Provinsi',
              items: const ['Jawa Timur', 'Jawa Tengah', 'Jawa Barat'],
              value: form.provinsi,
              onChanged: (v) => form.setDropdown(() => form.provinsi = v),
            ),
            OpDropdown(
              label: 'Kota/Kabupaten',
              items: const ['Kab. Kediri', 'Kab. Pacitan', 'Kota Surabaya'],
              value: form.kota,
              onChanged: (v) => form.setDropdown(() => form.kota = v),
            ),
            OpDropdown(
              label: 'Kecamatan',
              items: const ['Grogol', 'Pacitan', 'Kebonagung'],
              value: form.kecamatan,
              onChanged: (v) => form.setDropdown(() => form.kecamatan = v),
            ),
            OpDropdown(
              label: 'Kelurahan/Desa',
              items: const ['Gambyok', 'Sukoharjo', 'Bangunsari'],
              value: form.kelurahan,
              onChanged: (v) => form.setDropdown(() => form.kelurahan = v),
            ),
            OpTextField(
              label: 'Keterangan Lokasi',
              controller: form.ketLokasi,
              maxLines: 2,
              hint: 'Patok / dusun / catatan lokasi',
            ),
          ],
        ),
      ],
    );
  }
}

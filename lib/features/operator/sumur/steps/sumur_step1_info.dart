import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/field_info.dart';
import '../../shared/form_design.dart';
import '../../intake_sungai/widgets/op_gps_kondisi.dart';
import '../sumur_form_provider.dart';

/// Sumur Tab 1: Info Dasar (putih, aksen navy-biru seperti Mata Air).
class SumurStep1Info extends StatelessWidget {
  const SumurStep1Info({super.key});

  Future<void> _pilihTanggal(
    BuildContext context,
    SumurFormProvider form,
  ) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: form.tglMulaiOperasi ?? DateTime.now(),
      firstDate: DateTime(1980),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) form.setTanggal(picked);
  }

  @override
  Widget build(BuildContext context) {
    final form = context.watch<SumurFormProvider>();
    return Column(
      children: [
        OpSectionCard(
          title: 'Informasi Dasar',
          icon: Icons.info_outline_rounded,
          accent: FormDesign.sumur,
          children: [
            OpTextField(
              label: 'Kode Integrasi',
              controller: form.kodeIntegrasi,
              readOnly: true,
            ),
            OpTextField(
              label: 'Kode Integrasi Monev',
              controller: form.kodeMonev,
              hint: 'Isi kode integrasi Monev (opsional)',
              info: FieldInfo.kodeIntegrasiMonev,
            ),
            OpTextField(
              label: 'Kode Sumur',
              controller: form.kodeSumur,
              required: true,
            ),
            OpTextField(
              label: 'Nama Sumur',
              controller: form.namaSumur,
              required: true,
              info: FieldInfo.namaSumur,
            ),
            OpDropdown(
              label: 'Fungsi Sumur',
              items: SumurOptions.fungsiSumur,
              value: form.fungsiSumur,
              required: true,
              onChanged: (v) => form.setDropdown(() => form.fungsiSumur = v),
            ),
            OpDropdown(
              label: 'Status Pekerjaan',
              items: SumurCommon.statusPekerjaan,
              value: form.statusPekerjaan,
              onChanged: (v) =>
                  form.setDropdown(() => form.statusPekerjaan = v),
            ),
            OpDropdown(
              label: 'Status Operasi',
              items: SumurCommon.statusOperasi,
              value: form.statusOperasi,
              required: true,
              onChanged: (v) => form.setDropdown(() => form.statusOperasi = v),
            ),
            OpTextField(
              label: 'Keterangan Operasi',
              controller: form.keteranganOperasi,
              maxLines: 3,
            ),
            OpDropdown(
              label: 'Tagging Project',
              items: SumurCommon.tagging,
              value: form.taggingProject,
              info: FieldInfo.taggingProject,
              onChanged: (v) => form.setDropdown(() => form.taggingProject = v),
            ),
            OpTextField(
              label: 'Nomor Perpres',
              controller: form.nomorPerpres,
              info: FieldInfo.nomorPerpres,
            ),
            OpTextField(
              label: 'Tanggal Mulai Operasi',
              readOnly: true,
              controller: form.tglLabel,
              hint: 'DD/MM/YYYY',
              suffix: const Icon(Icons.calendar_month_outlined, size: 20),
              onTap: () => _pilihTanggal(context, form),
            ),
            OpDropdown(
              label: 'Jenis Sumur',
              items: SumurOptions.jenisSumur,
              value: form.jenisSumur,
              onChanged: (v) => form.setDropdown(() => form.jenisSumur = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Koordinat & Peta Lokasi',
          icon: Icons.map_outlined,
          accent: FormDesign.sumur,
          children: [
            OpGpsField(
              latController: form.lat,
              lngController: form.lng,
              elevController: form.elevasi,
              elevRequired: true,
              onChanged: () => form.setDropdown(() {}),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Informasi Wilayah Sungai',
          icon: Icons.account_tree_outlined,
          accent: FormDesign.sumur,
          children: [
            OpDropdown(
              label: 'Nama Balai',
              items: form.balaiLocked ? [form.namaBalai!] : SumurCommon.balai,
              value: form.namaBalai,
              required: true,
              enabled: !form.balaiLocked,
              onChanged: (v) => form.setDropdown(() => form.namaBalai = v),
            ),
            OpDropdown(
              label: 'Nama WS',
              items: SumurCommon.ws,
              value: form.namaWs,
              required: true,
              onChanged: (v) => form.setDropdown(() => form.namaWs = v),
            ),
            OpDropdown(
              label: 'Nama CAT',
              items: const ['CAT EROMOKO', 'CAT METRO-KOTABUMI', 'CAT LAINNYA'],
              value: form.namaCat,
              onChanged: (v) => form.setDropdown(() => form.namaCat = v),
            ),
            OpDropdown(
              label: 'Nama DAS',
              items: SumurCommon.das,
              value: form.namaDas,
              onChanged: (v) => form.setDropdown(() => form.namaDas = v),
            ),
            OpDropdown(
              label: 'Kewenangan',
              items: SumurCommon.kewenangan,
              value: form.kewenangan,
              onChanged: (v) => form.setDropdown(() => form.kewenangan = v),
            ),
            OpDropdown(
              label: 'Lintas Kewenangan',
              items: SumurCommon.lintas,
              value: form.lintasKewenangan,
              onChanged: (v) =>
                  form.setDropdown(() => form.lintasKewenangan = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Lokasi Administratif',
          subtitle: 'Dropdown berjenjang (data dummy untuk preview)',
          icon: Icons.location_city_outlined,
          accent: FormDesign.sumur,
          children: [
            OpDropdown(
              label: 'Provinsi',
              items: const ['Jawa Timur', 'Jawa Tengah', 'Jawa Barat'],
              value: form.provinsi,
              required: true,
              onChanged: (v) => form.setDropdown(() => form.provinsi = v),
            ),
            OpDropdown(
              label: 'Kota/Kabupaten',
              items: const ['Kab. Pacitan', 'Kab. Kediri', 'Kota Surabaya'],
              value: form.kota,
              required: true,
              onChanged: (v) => form.setDropdown(() => form.kota = v),
            ),
            OpDropdown(
              label: 'Kecamatan',
              items: const ['Pacitan', 'Kebonagung', 'Arjosari'],
              value: form.kecamatan,
              required: true,
              onChanged: (v) => form.setDropdown(() => form.kecamatan = v),
            ),
            OpDropdown(
              label: 'Kelurahan/Desa',
              items: const ['Sukoharjo', 'Bangunsari', 'Sumberharjo'],
              value: form.kelurahan,
              required: true,
              onChanged: (v) => form.setDropdown(() => form.kelurahan = v),
            ),
          ],
        ),
      ],
    );
  }
}

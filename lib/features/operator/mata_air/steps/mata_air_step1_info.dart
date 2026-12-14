import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/field_info.dart';
import '../../shared/form_design.dart';
import '../../intake_sungai/widgets/op_gps_kondisi.dart';
import '../mata_air_form_provider.dart';

/// Mata Air Tab 1: Info Dasar (putih, aksen navy-biru).
class MataAirStep1Info extends StatelessWidget {
  const MataAirStep1Info({super.key});

  Future<void> _pilihTanggal(
    BuildContext context,
    MataAirFormProvider form,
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
    final form = context.watch<MataAirFormProvider>();
    return Column(
      children: [
        OpSectionCard(
          title: 'Informasi Dasar',
          icon: Icons.info_outline_rounded,
          accent: FormDesign.mataAir,
          children: [
            OpTextField(
              label: 'Kode Integrasi',
              controller: form.kodeIntegrasi,
              readOnly: true,
            ),
            OpTextField(
              label: 'Nama Mata Air',
              controller: form.namaMataAir,
              required: true,
            ),
            OpTextField(
              label: 'Nama Sistem Air Baku',
              controller: form.namaSistem,
            ),
            OpTextField(
              label: 'Nama Objek Infrastruktur',
              controller: form.namaObjek,
            ),
            OpDropdown(
              label: 'Status Pekerjaan',
              items: MataAirCommon.statusPekerjaan,
              value: form.statusPekerjaan,
              onChanged: (v) =>
                  form.setDropdown(() => form.statusPekerjaan = v),
            ),
            OpDropdown(
              label: 'Status Operasi',
              items: MataAirCommon.statusOperasi,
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
              items: MataAirCommon.tagging,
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
              label: 'Jenis Sistem',
              items: MataAirCommon.jenisSistem,
              value: form.jenisSistem,
              onChanged: (v) => form.setDropdown(() => form.jenisSistem = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Koordinat & Peta Lokasi',
          icon: Icons.map_outlined,
          accent: FormDesign.mataAir,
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
          accent: FormDesign.mataAir,
          children: [
            OpDropdown(
              label: 'Nama Balai',
              items: form.balaiLocked ? [form.namaBalai!] : MataAirCommon.balai,
              value: form.namaBalai,
              required: true,
              enabled: !form.balaiLocked,
              onChanged: (v) => form.setDropdown(() => form.namaBalai = v),
            ),
            OpDropdown(
              label: 'Nama WS',
              items: MataAirCommon.ws,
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
              items: MataAirCommon.das,
              value: form.namaDas,
              onChanged: (v) => form.setDropdown(() => form.namaDas = v),
            ),
            OpDropdown(
              label: 'Kewenangan',
              items: MataAirCommon.kewenangan,
              value: form.kewenangan,
              onChanged: (v) => form.setDropdown(() => form.kewenangan = v),
            ),
            OpDropdown(
              label: 'Lintas Kewenangan',
              items: MataAirCommon.lintas,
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
          accent: FormDesign.mataAir,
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

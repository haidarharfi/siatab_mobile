import '../../shared/op_master_picker.dart';
import '../../../../data/master_data_repository.dart' show MasterKind;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/field_info.dart';
import '../../shared/form_design.dart';
import '../../intake_sungai/widgets/op_gps_kondisi.dart';
import '../mata_air_form_provider.dart';
import '../../../../data/region_repository.dart';
import '../../shared/region_cascade_fields.dart';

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
              required: true,
              maxLines: 3,
              hint: 'Wajib diisi. Tulis "-" bila tidak ada keterangan',
              info: FieldInfo.keteranganOperasi,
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
            if (form.isSpam)
              OpDropdown(
                label: 'Jenis SPAM',
                items: MataAirOptions.jenisSpam,
                value: form.jenisSpam,
                required: true,
                onChanged: (v) => form.setDropdown(() => form.jenisSpam = v),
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
            OpMasterPicker(
              label: 'Nama Balai',
              kind: MasterKind.balai,
              value: form.namaBalai,
              required: true,
              enabled: !form.balaiLocked,
              onChanged: (v) => form.setDropdown(() => form.namaBalai = v),
            ),
            OpMasterPicker(
              label: 'Nama WS',
              kind: MasterKind.wilayahSungai,
              value: form.namaWs,
              required: true,
              onChanged: (v) => form.setDropdown(() => form.namaWs = v),
            ),
            OpMasterPicker(
              label: 'Nama CAT',
              kind: MasterKind.cat,
              value: form.namaCat,
              onChanged: (v) => form.setDropdown(() => form.namaCat = v),
            ),
            OpMasterPicker(
              label: 'Nama DAS',
              kind: MasterKind.das,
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
          subtitle: 'Data wilayah resmi dari server SIATAB',
          icon: Icons.location_city_outlined,
          accent: FormDesign.mataAir,
          children: [
            RegionCascadeFields(
              provinsi: form.provinsi,
              kota: form.kota,
              kecamatan: form.kecamatan,
              kelurahan: form.kelurahan,
              requiredLevels: {
                RegionLevel.provinsi,
                RegionLevel.kota,
                RegionLevel.kecamatan,
                RegionLevel.kelurahan,
              },
              onChanged: (prov, kota, kec, kel) => form.setDropdown(() {
                form
                  ..provinsi = prov
                  ..kota = kota
                  ..kecamatan = kec
                  ..kelurahan = kel;
              }),
            ),
          ],
        ),
      ],
    );
  }
}

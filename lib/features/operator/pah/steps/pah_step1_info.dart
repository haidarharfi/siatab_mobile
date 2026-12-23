import '../../shared/op_master_picker.dart';
import '../../../../data/master_data_repository.dart' show MasterKind;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/field_info.dart';
import '../../shared/form_design.dart';
import '../../intake_sungai/widgets/op_gps_kondisi.dart';
import '../pah_form_provider.dart';
import '../../../../data/region_repository.dart';
import '../../shared/region_cascade_fields.dart';

/// PAH Tab 1: Info Dasar (putih, aksen ungu).
class PahStep1Info extends StatefulWidget {
  const PahStep1Info({super.key});

  @override
  State<PahStep1Info> createState() => _PahStep1InfoState();
}

class _PahStep1InfoState extends State<PahStep1Info> {
  Future<void> _pilihTanggal(PahFormProvider form) async {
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
    final form = context.watch<PahFormProvider>();
    return Column(
      children: [
        OpSectionCard(
          title: 'Informasi Dasar',
          icon: Icons.info_outline_rounded,
          accent: FormDesign.pah,
          children: [
            OpTextField(
              label: 'Kode Integrasi',
              controller: form.kodeIntegrasi,
              readOnly: true,
            ),
            OpDropdown(
              label: 'Kelompok Data Dasar',
              items: PahOptions.kelompokData,
              value: form.kelompokData,
              required: true,
              onChanged: (v) => form.setDropdown(() => form.kelompokData = v),
            ),
            OpTextField(
              label: 'Sumber Air Baku',
              controller: form.sumberAir,
              hint: 'cth: Air Hujan Atap',
            ),
            OpTextField(
              label: 'Nama Objek Infrastruktur',
              controller: form.namaObjek,
              required: true,
            ),
            OpDropdown(
              label: 'Status Pekerjaan',
              items: PahCommon.statusPekerjaan,
              value: form.statusPekerjaan,
              onChanged: (v) =>
                  form.setDropdown(() => form.statusPekerjaan = v),
            ),
            OpDropdown(
              label: 'Status Operasi',
              items: PahCommon.statusOperasi,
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
              items: PahCommon.tagging,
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
              hint: 'Pilih tanggal',
              suffix: const Icon(Icons.calendar_month_outlined, size: 20),
              onTap: () => _pilihTanggal(form),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Koordinat & Peta',
          icon: Icons.map_outlined,
          accent: FormDesign.pah,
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
          title: 'Wilayah & Lokasi',
          icon: Icons.account_tree_outlined,
          accent: FormDesign.pah,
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
              onChanged: (v) => form.setDropdown(() => form.namaWs = v),
            ),
            OpMasterPicker(
              label: 'Nama CAT',
              kind: MasterKind.cat,
              value: form.namaCat,
              required: true,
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
              items: PahCommon.kewenangan,
              value: form.kewenangan,
              onChanged: (v) => form.setDropdown(() => form.kewenangan = v),
            ),
            OpDropdown(
              label: 'Lintas Kewenangan',
              items: PahCommon.lintas,
              value: form.lintasKewenangan,
              onChanged: (v) =>
                  form.setDropdown(() => form.lintasKewenangan = v),
            ),
            RegionCascadeFields(
              provinsi: form.provinsi,
              kota: form.kota,
              kecamatan: form.kecamatan,
              kelurahan: form.kelurahan,
              requiredLevels: {RegionLevel.provinsi},
              kotaLabel: 'Kabupaten/Kota',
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

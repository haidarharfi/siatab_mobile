import '../../shared/op_master_picker.dart';
import '../../../../data/master_data_repository.dart' show MasterKind;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../intake_form_provider.dart';
import '../../shared/field_info.dart';
import '../../shared/form_design.dart';
import '../widgets/op_fields.dart';
import '../widgets/op_gps_kondisi.dart';
import '../../../../data/region_repository.dart';
import '../../shared/region_cascade_fields.dart';

/// Langkah 1: Info Dasar (informasi dasar + koordinat + WS + administrasi).
class Step1InfoDasar extends StatefulWidget {
  const Step1InfoDasar({super.key});

  @override
  State<Step1InfoDasar> createState() => _Step1InfoDasarState();
}

class _Step1InfoDasarState extends State<Step1InfoDasar> {
  late final TextEditingController _tglController;

  @override
  void initState() {
    super.initState();
    _tglController = TextEditingController(
      text: _formatTanggal(context.read<IntakeFormProvider>().tglMulaiOperasi),
    );
  }

  @override
  void dispose() {
    _tglController.dispose();
    super.dispose();
  }

  static String _formatTanggal(DateTime? value) =>
      value == null ? '' : DateFormat('dd/MM/yyyy').format(value);

  Future<void> _pilihTanggal(IntakeFormProvider form) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: form.tglMulaiOperasi ?? DateTime.now(),
      firstDate: DateTime(1980),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      form.setTanggal(picked);
      _tglController.text = _formatTanggal(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final form = context.watch<IntakeFormProvider>();

    return Column(
      children: [
        OpSectionCard(
          title: 'Informasi Dasar',
          icon: Icons.info_outline_rounded,
          accent: FormDesign.intakeSungai,
          children: [
            OpTextField(
              label: 'Kode Integrasi',
              controller: form.kodeIntegrasi,
              readOnly: true,
            ),
            OpTextField(
              label: 'Nama Sungai',
              controller: form.namaSungai,
              hint: 'cth: Grindulu',
            ),
            OpTextField(
              label: 'Nama Sistem Air Baku',
              controller: form.namaSistem,
              hint: 'cth: SPAB Intake Pacitan',
            ),
            OpTextField(
              label: 'Nama Objek Infrastruktur',
              controller: form.namaObjek,
              required: true,
            ),
            OpDropdown(
              label: 'Tahun Pengadaan',
              items: IntakeOptions.years(),
              value: form.tahunPengadaan,
              onChanged: (v) => form.setDropdown(() => form.tahunPengadaan = v),
            ),
            OpDropdown(
              label: 'Jenis Intake',
              items: IntakeOptions.jenisIntake,
              value: form.jenisIntake,
              onChanged: (v) => form.setDropdown(() => form.jenisIntake = v),
            ),
            OpDropdown(
              label: 'Status Pekerjaan',
              items: IntakeOptions.statusPekerjaan,
              value: form.statusPekerjaan,
              onChanged: (v) =>
                  form.setDropdown(() => form.statusPekerjaan = v),
            ),
            OpDropdown(
              label: 'Status Operasi',
              items: IntakeOptions.statusOperasi,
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
              items: IntakeOptions.taggingProject,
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
              controller: _tglController,
              hint: 'Pilih tanggal',
              suffix: const Icon(Icons.calendar_month_outlined, size: 20),
              onTap: () => _pilihTanggal(form),
            ),
            OpDropdown(
              label: 'Jenis Sistem',
              items: IntakeOptions.jenisSistem,
              value: form.jenisSistem,
              onChanged: (v) => form.setDropdown(() => form.jenisSistem = v),
            ),
            OpDropdown(
              label: 'Sumber Air',
              items: IntakeOptions.sumberAir,
              value: form.sumberAirIntake,
              required: true,
              onChanged: (v) =>
                  form.setDropdown(() => form.sumberAirIntake = v),
            ),
            if (form.jenisSistem == 'Sistem Penyediaan Air Minum (SPAM)')
              OpDropdown(
                label: 'Jenis SPAM',
                items: IntakeOptions.jenisSpam,
                value: form.jenisSpam,
                onChanged: (v) => form.setDropdown(() => form.jenisSpam = v),
              ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Koordinat & Peta',
          icon: Icons.map_outlined,
          accent: FormDesign.intakeSungai,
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
          title: 'Informasi Wilayah Sungai',
          icon: Icons.account_tree_outlined,
          accent: FormDesign.intakeSungai,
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
              label: 'Nama DAS',
              kind: MasterKind.das,
              value: form.namaDas,
              onChanged: (v) => form.setDropdown(() => form.namaDas = v),
            ),
            OpDropdown(
              label: 'Kewenangan',
              items: IntakeOptions.kewenangan,
              value: form.kewenangan,
              onChanged: (v) => form.setDropdown(() => form.kewenangan = v),
            ),
            OpDropdown(
              label: 'Lintas Kewenangan',
              items: IntakeOptions.lintasKewenangan,
              value: form.lintasKewenangan,
              onChanged: (v) =>
                  form.setDropdown(() => form.lintasKewenangan = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Lokasi Administrasi',
          subtitle: 'Data wilayah resmi dari server SIATAB',
          icon: Icons.location_city_outlined,
          accent: FormDesign.intakeSungai,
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

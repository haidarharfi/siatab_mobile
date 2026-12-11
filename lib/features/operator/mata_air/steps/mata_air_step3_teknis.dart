import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/form_design.dart';
import '../mata_air_form_provider.dart';

/// Mata Air Tab 3: Data Teknis.
class MataAirStep3Teknis extends StatelessWidget {
  const MataAirStep3Teknis({super.key});

  @override
  Widget build(BuildContext context) {
    final form = context.watch<MataAirFormProvider>();
    const dec = TextInputType.numberWithOptions(decimal: true);
    return Column(
      children: [
        OpSectionCard(
          title: 'Teknis',
          icon: Icons.engineering_outlined,
          accent: FormDesign.mataAir,
          children: [
            OpTextField(
              label: 'Luas DTA (km²)',
              controller: form.luasDta,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Kapasitas Tampungan (m³)',
              controller: form.kapasitasTampungan,
              keyboardType: dec,
            ),
            OpDropdown(
              label: 'Sistem Pengambilan Air',
              items: const ['Gravitasi', 'Pompa', 'Kombinasi'],
              value: form.sistemPengambilan,
              onChanged: (v) =>
                  form.setDropdown(() => form.sistemPengambilan = v),
            ),
            OpTextField(
              label: 'Tahun Mulai Pembangunan',
              controller: form.tahunMulai,
              keyboardType: TextInputType.number,
            ),
            OpTextField(
              label: 'Tahun Selesai Pembangunan',
              controller: form.tahunSelesai,
              keyboardType: TextInputType.number,
            ),
            OpTextField(
              label: 'Tahun Rehabilitasi',
              controller: form.tahunRehab,
              keyboardType: TextInputType.number,
              hint: '0 bila belum pernah',
            ),
            OpDropdown(
              label: 'Status Serah Terima Kelola',
              items: MataAirCommon.serah,
              value: form.serahTerima,
              onChanged: (v) => form.setDropdown(() => form.serahTerima = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Aset',
          icon: Icons.landscape_outlined,
          accent: FormDesign.mataAir,
          children: [
            OpTextField(label: 'Status Tanah', controller: form.statusTanah),
            OpTextField(
              label: 'Luas Bangunan (m²)',
              controller: form.luasBangunan,
              keyboardType: dec,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Pompa',
          icon: Icons.settings_rounded,
          accent: FormDesign.mataAir,
          children: [
            OpDropdown(
              label: 'Jenis Pompa',
              items: const ['Sentrifugal', 'Submersible', 'Axial'],
              value: form.jenisPompa,
              onChanged: (v) => form.setDropdown(() => form.jenisPompa = v),
            ),
            OpTextField(
              label: 'Head Pompa (m)',
              controller: form.headPompa,
              keyboardType: dec,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Debit (l/det)',
          icon: Icons.speed_rounded,
          accent: FormDesign.mataAir,
          children: [
            OpTextField(
              label: 'Yang Dimanfaatkan (l/det)',
              controller: form.debitDimanfaatkan,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Pengukuran Sesaat (l/det)',
              controller: form.debitSesaat,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Musim Kemarau (l/det)',
              controller: form.debitKemarau,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Musim Hujan (l/det)',
              controller: form.debitHujan,
              keyboardType: dec,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Jaringan Air Baku',
          icon: Icons.cable_outlined,
          accent: FormDesign.mataAir,
          children: [
            OpTextField(
              label: 'Panjang Jaringan (m)',
              controller: form.panjJaringanAB,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Reservoar (m³)',
              controller: form.reservoar,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Hidran Umum (unit)',
              controller: form.hidran,
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Jaringan Irigasi',
          icon: Icons.spa_outlined,
          accent: FormDesign.mataAir,
          children: [
            OpTextField(
              label: 'Panjang Jaringan (m)',
              controller: form.panjJaringanIr,
              keyboardType: dec,
            ),
            OpDropdown(
              label: 'Sistem Jaringan',
              items: MataAirOptions.sistemJaringan,
              value: form.sistemJaringan,
              onChanged: (v) => form.setDropdown(() => form.sistemJaringan = v),
            ),
            OpTextField(
              label: 'Jumlah Box Bagi (unit)',
              controller: form.boxBagi,
              keyboardType: TextInputType.number,
            ),
            OpTextField(
              label: 'Jumlah Sprinkler (unit)',
              controller: form.sprinkler,
              keyboardType: TextInputType.number,
            ),
            OpDropdown(
              label: 'Musim Tanam MT1 (Bulan)',
              items: MataAirOptions.bulan,
              value: form.mt1,
              onChanged: (v) => form.setDropdown(() => form.mt1 = v),
            ),
            OpDropdown(
              label: 'Musim Tanam MT2 (Bulan)',
              items: MataAirOptions.bulan,
              value: form.mt2,
              onChanged: (v) => form.setDropdown(() => form.mt2 = v),
            ),
            OpDropdown(
              label: 'Musim Tanam MT3 (Bulan)',
              items: MataAirOptions.bulan,
              value: form.mt3,
              onChanged: (v) => form.setDropdown(() => form.mt3 = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Kelembagaan / Pengelola',
          icon: Icons.groups_outlined,
          accent: FormDesign.mataAir,
          children: [
            OpTextField(label: 'Nama Lembaga', controller: form.namaLembaga),
            OpTextField(
              label: 'Legalitas Badan Hukum',
              controller: form.legalitas,
            ),
            OpTextField(
              label: 'Tahun Berdiri',
              controller: form.tahunBerdiri,
              keyboardType: TextInputType.number,
            ),
            OpTextField(
              label: 'No. Kontak Ketua/Operator',
              controller: form.kontak,
              keyboardType: TextInputType.phone,
            ),
          ],
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/form_design.dart';
import '../sumur_form_provider.dart';

/// Sumur Tab 3: Data Teknis.
class SumurStep3Teknis extends StatelessWidget {
  const SumurStep3Teknis({super.key});

  @override
  Widget build(BuildContext context) {
    final form = context.watch<SumurFormProvider>();
    const dec = TextInputType.numberWithOptions(decimal: true);
    return Column(
      children: [
        OpSectionCard(
          title: 'Teknis',
          icon: Icons.engineering_outlined,
          accent: FormDesign.sumur,
          children: [
            OpTextField(
              label: 'Kedalaman Sumur (m)',
              controller: form.kedalamanSumur,
              required: true,
              keyboardType: dec,
            ),
            OpDropdown(
              label: 'Jenis Pipa Konstruksi',
              items: SumurOptions.jenisPipa,
              value: form.jenisPipa,
              onChanged: (v) => form.setDropdown(() => form.jenisPipa = v),
            ),
            OpTextField(
              label: 'Kedalaman Screen (m)',
              controller: form.kedalamanScreen,
              hint: 'cth: 1,2 - 1,5 ; 4,5 - 6,7',
            ),
            OpTextField(
              label: 'Panjang Screen (m)',
              controller: form.panjangScreen,
              keyboardType: dec,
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
            OpDropdown(
              label: 'Jenis Screen',
              items: SumurOptions.jenisScreen,
              value: form.jenisScreen,
              onChanged: (v) => form.setDropdown(() => form.jenisScreen = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'History Pemeliharaan',
          icon: Icons.history_rounded,
          accent: FormDesign.sumur,
          children: [
            OpDropdown(
              label: 'Status Pemeliharaan',
              items: SumurOptions.statusPemeliharaan,
              value: form.statusPemeliharaan,
              onChanged: (v) =>
                  form.setDropdown(() => form.statusPemeliharaan = v),
            ),
            OpTextField(
              label: 'Tahun Pemeliharaan',
              controller: form.tahunPemeliharaan,
              keyboardType: TextInputType.number,
              hint: '0 bila belum pernah',
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Pertanian',
          icon: Icons.agriculture_outlined,
          accent: FormDesign.sumur,
          children: [
            OpDropdown(
              label: 'Index Pertanaman',
              items: SumurOptions.indexPertanaman,
              value: form.indexPertanaman,
              onChanged: (v) =>
                  form.setDropdown(() => form.indexPertanaman = v),
            ),
            OpTextField(
              label: 'Luas Baku Musim 1 (ha)',
              controller: form.luasBaku1,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Luas Baku Musim 2 (ha)',
              controller: form.luasBaku2,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Luas Baku Musim 3 (ha)',
              controller: form.luasBaku3,
              keyboardType: dec,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Pompa',
          icon: Icons.settings_rounded,
          accent: FormDesign.sumur,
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
            OpTextField(
              label: 'Kedalaman Pompa (m)',
              controller: form.kedalamanPompa,
              keyboardType: dec,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Sumber Daya',
          icon: Icons.bolt_outlined,
          accent: FormDesign.sumur,
          children: [
            OpDropdown(
              label: 'Jenis Sumber Daya Pompa',
              items: SumurOptions.sumberDaya,
              value: form.sumberDaya,
              onChanged: (v) => form.setDropdown(() => form.sumberDaya = v),
            ),
            OpTextField(
              label: 'Biaya Operasional per Bulan (Rp)',
              controller: form.biayaBulanan,
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Aset',
          icon: Icons.landscape_outlined,
          accent: FormDesign.sumur,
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
          title: 'Jaringan Air Baku',
          icon: Icons.cable_outlined,
          accent: FormDesign.sumur,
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
          title: 'JIAT (Jaringan Irigasi Air Tanah)',
          icon: Icons.spa_outlined,
          accent: FormDesign.sumur,
          children: [
            OpTextField(
              label: 'Panjang Jaringan (m)',
              controller: form.panjJaringanJIAT,
              keyboardType: dec,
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
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Kelembagaan & Monitoring',
          icon: Icons.groups_outlined,
          accent: FormDesign.sumur,
          children: [
            OpTextField(
              label: 'Nama Lembaga',
              controller: form.namaLembaga,
              hint: 'Kelompok P3A / HIPPA / Pokmas',
            ),
            OpDropdown(
              label: 'Jenis Monitoring Realtime',
              items: SumurOptions.jenisMonitoring,
              value: form.jenisMonitoring,
              onChanged: (v) =>
                  form.setDropdown(() => form.jenisMonitoring = v),
            ),
          ],
        ),
      ],
    );
  }
}

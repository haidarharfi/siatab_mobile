import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../intake_form_provider.dart';
import '../../shared/form_design.dart';
import '../widgets/op_fields.dart';

/// Langkah 3: Data Teknis.
class Step3Teknis extends StatelessWidget {
  const Step3Teknis({super.key});

  @override
  Widget build(BuildContext context) {
    final form = context.watch<IntakeFormProvider>();
    const numType = TextInputType.numberWithOptions(decimal: true);
    return Column(
      children: [
        OpSectionCard(
          title: 'Teknis Umum',
          icon: Icons.engineering_outlined,
          accent: FormDesign.intakeSungai,
          children: [
            OpTextField(
              label: 'Luas DTA (km²)',
              controller: form.luasDta,
              keyboardType: numType,
            ),
            OpTextField(
              label: 'Kapasitas Tampungan (m³)',
              controller: form.kapasitasTampungan,
              keyboardType: numType,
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
              controller: form.tahunMulaiPembangunan,
              required: true,
              keyboardType: TextInputType.number,
              hint: 'cth: 2009',
            ),
            OpTextField(
              label: 'Tahun Selesai Pembangunan',
              controller: form.tahunSelesaiPembangunan,
              keyboardType: TextInputType.number,
            ),
            OpTextField(
              label: 'Tahun Rehabilitasi',
              controller: form.tahunRehabilitasi,
              keyboardType: TextInputType.number,
            ),
            OpDropdown(
              label: 'Status Serah Terima Kelola',
              items: IntakeOptions.statusSerahTerima,
              value: form.statusSerahTerima,
              onChanged: (v) =>
                  form.setDropdown(() => form.statusSerahTerima = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Pompa',
          icon: Icons.settings_rounded,
          accent: FormDesign.intakeSungai,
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
              keyboardType: numType,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Sumber Penggerak',
          icon: Icons.bolt_outlined,
          accent: FormDesign.intakeSungai,
          children: [
            OpTextField(
              label: 'Listrik (kVA)',
              controller: form.listrikKva,
              keyboardType: numType,
            ),
            OpTextField(
              label: 'Solar Cell (kVA)',
              controller: form.solarKva,
              keyboardType: numType,
            ),
            OpTextField(
              label: 'Genset (kVA)',
              controller: form.gensetKva,
              keyboardType: numType,
            ),
            OpTextField(
              label: 'Biaya Operasional / Bulan (Rp)',
              controller: form.biayaOperasional,
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Debit',
          icon: Icons.water_drop_outlined,
          accent: FormDesign.intakeSungai,
          children: [
            OpTextField(
              label: 'Q90 (m³/dt)',
              controller: form.q90,
              keyboardType: numType,
            ),
            OpTextField(
              label: 'Debit Pengambilan (m³/dt)',
              controller: form.debitPengambilan,
              keyboardType: numType,
            ),
            OpTextField(
              label: 'Idle Capacity (m³/dt)',
              controller: form.idleCapacity,
              keyboardType: numType,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Jaringan Air Baku',
          icon: Icons.cable_outlined,
          accent: FormDesign.intakeSungai,
          children: [
            OpTextField(
              label: 'Panjang Jaringan (m)',
              controller: form.panjangJaringan,
              keyboardType: numType,
            ),
            OpTextField(
              label: 'Reservoar (m³)',
              controller: form.reservoar,
              keyboardType: numType,
            ),
            OpTextField(
              label: 'Hidran Umum (unit)',
              controller: form.hidranUmum,
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Aset & Lahan',
          icon: Icons.landscape_outlined,
          accent: FormDesign.intakeSungai,
          children: [
            OpTextField(label: 'Status Tanah', controller: form.statusTanah),
            OpTextField(
              label: 'Luas Bangunan (m²)',
              controller: form.luasBangunan,
              keyboardType: numType,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Kelembagaan / Pengelola',
          icon: Icons.groups_outlined,
          accent: FormDesign.intakeSungai,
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
              label: 'Kontak Ketua / Operator',
              controller: form.kontakOperator,
              keyboardType: TextInputType.phone,
            ),
          ],
        ),
      ],
    );
  }
}

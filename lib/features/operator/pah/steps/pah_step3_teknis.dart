import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/form_design.dart';
import '../pah_form_provider.dart';

/// PAH Tab 3: Data Teknis.
class PahStep3Teknis extends StatelessWidget {
  const PahStep3Teknis({super.key});

  @override
  Widget build(BuildContext context) {
    final form = context.watch<PahFormProvider>();
    return Column(
      children: [
        OpSectionCard(
          title: 'Pembangunan',
          icon: Icons.engineering_outlined,
          accent: FormDesign.pah,
          children: [
            OpTextField(
              label: 'Tahun Mulai Pembangunan',
              controller: form.tahunMulai,
              keyboardType: TextInputType.number,
              hint: 'cth: 2022',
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
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Aset & Bangunan',
          icon: Icons.home_work_outlined,
          accent: FormDesign.pah,
          children: [
            OpTextField(label: 'Status Tanah', controller: form.statusTanah),
            OpTextField(
              label: 'Luas Bangunan (m²)',
              controller: form.luasBangunan,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
            OpTextField(
              label: 'Jumlah Bangunan (unit)',
              controller: form.jumlahBangunan,
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Kelembagaan / Pengelola',
          icon: Icons.groups_outlined,
          accent: FormDesign.pah,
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

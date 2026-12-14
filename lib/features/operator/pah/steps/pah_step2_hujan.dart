import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/form_design.dart';
import '../pah_form_provider.dart';

/// PAH Tab 2: Data Curah Hujan.
class PahStep2Hujan extends StatelessWidget {
  const PahStep2Hujan({super.key});

  @override
  Widget build(BuildContext context) {
    final form = context.watch<PahFormProvider>();
    const numType = TextInputType.numberWithOptions(decimal: true);
    return Column(
      children: [
        OpSectionCard(
          title: 'Sistem Pengambilan',
          icon: Icons.water_drop_outlined,
          accent: FormDesign.pah,
          children: [
            OpDropdown(
              label: 'Sistem Pengambilan Air',
              items: PahOptions.sistemPengambilan,
              value: form.sistemPengambilan,
              onChanged: (v) =>
                  form.setDropdown(() => form.sistemPengambilan = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Data Curah Hujan',
          icon: Icons.cloud_outlined,
          accent: FormDesign.pah,
          children: [
            OpTextField(
              label: 'Curah Hujan Rata-Rata (mm/thn)',
              controller: form.curahHujan,
              keyboardType: numType,
              hint: 'cth: 2500',
            ),
            OpTextField(
              label: 'Durasi Hujan Terlama (jam)',
              controller: form.durasiHujan,
              keyboardType: numType,
              hint: 'cth: 8',
            ),
            OpTextField(
              label: 'Luas Atap Penangkap (m²)',
              controller: form.luasAtap,
              keyboardType: numType,
              hint: 'cth: 120',
            ),
          ],
        ),
      ],
    );
  }
}

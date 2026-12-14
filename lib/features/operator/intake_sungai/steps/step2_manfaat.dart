import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../intake_form_provider.dart';
import '../../shared/form_design.dart';
import '../widgets/op_fields.dart';

/// Langkah 2: Manfaat.
class Step2Manfaat extends StatelessWidget {
  const Step2Manfaat({super.key});

  @override
  Widget build(BuildContext context) {
    final form = context.watch<IntakeFormProvider>();
    return Column(
      children: [
        OpSectionCard(
          title: 'Penerima Manfaat',
          icon: Icons.people_outline_rounded,
          accent: FormDesign.intakeSungai,
          children: [
            OpTextField(
              label: 'Jumlah Jiwa',
              controller: form.jiwa,
              required: true,
              keyboardType: TextInputType.number,
              hint: 'cth: 3000',
            ),
            OpTextField(
              label: 'Debit (liter/detik)',
              controller: form.debit,
              required: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              hint: 'cth: 20',
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Daerah Layanan',
          icon: Icons.location_on_outlined,
          accent: FormDesign.intakeSungai,
          children: [
            OpDropdown(
              label: 'Provinsi Layanan',
              items: const ['Jawa Timur', 'Jawa Tengah'],
              value: form.provLayanan,
              onChanged: (v) => form.setDropdown(() => form.provLayanan = v),
            ),
            OpDropdown(
              label: 'Kota Layanan',
              items: const ['Kab. Pacitan', 'Kab. Kediri'],
              value: form.kotaLayanan,
              onChanged: (v) => form.setDropdown(() => form.kotaLayanan = v),
            ),
            OpDropdown(
              label: 'Kecamatan Layanan',
              items: const ['Pacitan', 'Kebonagung'],
              value: form.kecLayanan,
              onChanged: (v) => form.setDropdown(() => form.kecLayanan = v),
            ),
            OpDropdown(
              label: 'Kelurahan Layanan',
              items: const ['Sukoharjo', 'Bangunsari'],
              value: form.kelLayanan,
              onChanged: (v) => form.setDropdown(() => form.kelLayanan = v),
            ),
          ],
        ),
      ],
    );
  }
}

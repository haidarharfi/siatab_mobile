import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../intake_form_provider.dart';
import '../../shared/form_design.dart';
import '../widgets/op_fields.dart';
import '../../../../data/region_repository.dart';
import '../../shared/region_cascade_fields.dart';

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
            RegionCascadeFields(
              provinsi: form.provLayanan,
              kota: form.kotaLayanan,
              kecamatan: form.kecLayanan,
              kelurahan: form.kelLayanan,
              labels: const {
                RegionLevel.provinsi: 'Provinsi Layanan',
                RegionLevel.kota: 'Kota Layanan',
                RegionLevel.kecamatan: 'Kecamatan Layanan',
                RegionLevel.kelurahan: 'Kelurahan Layanan',
              },
              onChanged: (prov, kota, kec, kel) => form.setDropdown(() {
                form
                  ..provLayanan = prov
                  ..kotaLayanan = kota
                  ..kecLayanan = kec
                  ..kelLayanan = kel;
              }),
            ),
          ],
        ),
      ],
    );
  }
}

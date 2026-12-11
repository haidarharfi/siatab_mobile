import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/form_design.dart';
import '../sumur_form_provider.dart';

/// Sumur Tab 2: Manfaat.
class SumurStep2Manfaat extends StatelessWidget {
  const SumurStep2Manfaat({super.key});

  @override
  Widget build(BuildContext context) {
    final form = context.watch<SumurFormProvider>();
    const dec = TextInputType.numberWithOptions(decimal: true);
    return Column(
      children: [
        OpSectionCard(
          title: 'Debit Pemompaan (l/det)',
          icon: Icons.speed_rounded,
          accent: FormDesign.sumur,
          children: [
            OpTextField(
              label: 'Debit Optimum (Pumping Test)',
              controller: form.debitOptimum,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Debit Pompa Terpasang',
              controller: form.debitPompa,
              required: true,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Debit Reserve',
              controller: form.debitReserve,
              keyboardType: dec,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Air Baku',
          icon: Icons.water_drop_outlined,
          accent: FormDesign.sumur,
          children: [
            OpTextField(
              label: 'Manfaat Jiwa (orang)',
              controller: form.jiwa,
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Irigasi (Ha)',
          icon: Icons.spa_outlined,
          accent: FormDesign.sumur,
          children: [
            OpTextField(
              label: 'Luas DI Awal (Ha)',
              controller: form.luasDiAwal,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Luas DI Saat Ini (Ha)',
              controller: form.luasDiSaatIni,
              keyboardType: dec,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Daerah Layanan Irigasi',
          icon: Icons.map_outlined,
          accent: FormDesign.sumur,
          children: [
            OpTextField(
              label: 'Nama Daerah Irigasi',
              controller: form.namaDI,
              hint: 'cth: DI Kedungdowo',
            ),
          ],
        ),
      ],
    );
  }
}

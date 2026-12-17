import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../intake_form_provider.dart';
import '../../shared/form_design.dart';
import '../widgets/op_fields.dart';
import '../widgets/op_gps_kondisi.dart';

/// Langkah 4: Kondisi fisik (kartu pilihan berwarna) + kesimpulan otomatis.
class Step4Kondisi extends StatelessWidget {
  const Step4Kondisi({super.key});

  Widget _komponen({
    required IconData icon,
    required String title,
    required String? value,
    required ValueChanged<String?> onChanged,
    required TextEditingController ketController,
    bool allowTidakAda = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: FormDesign.intakeSungai),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: FormDesign.ink,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        OpKondisiPicker(
          value: value,
          onChanged: onChanged,
          allowTidakAda: allowTidakAda,
        ),
        const SizedBox(height: 4),
        OpTextField(
          label: 'Keterangan',
          controller: ketController,
          maxLines: 2,
          hint: 'Cth: cat pelindung terkelupas sebagian',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final form = context.watch<IntakeFormProvider>();
    const divider = Divider(height: 28, color: FormDesign.line);
    return Column(
      children: [
        OpSectionCard(
          title: 'Penilaian Komponen Fisik',
          subtitle: 'Ketuk kondisi tiap komponen + isi keterangan',
          icon: Icons.fact_check_outlined,
          accent: FormDesign.intakeSungai,
          children: [
            _komponen(
              icon: Icons.water_rounded,
              title: 'Bangunan Intake',
              value: form.kondisiIntake,
              onChanged: (v) => form.setDropdown(() => form.kondisiIntake = v),
              ketController: form.ketIntake,
            ),
            divider,
            _komponen(
              icon: Icons.storage_rounded,
              title: 'Reservoir',
              allowTidakAda: true,
              value: form.kondisiReservoir,
              onChanged: (v) =>
                  form.setDropdown(() => form.kondisiReservoir = v),
              ketController: form.ketReservoir,
            ),
            divider,
            _komponen(
              icon: Icons.settings_rounded,
              title: 'Pompa',
              allowTidakAda: true,
              value: form.kondisiPompa,
              onChanged: (v) => form.setDropdown(() => form.kondisiPompa = v),
              ketController: form.ketPompa,
            ),
            divider,
            _komponen(
              icon: Icons.bolt_rounded,
              title: 'Penggerak',
              allowTidakAda: true,
              value: form.kondisiPenggerak,
              onChanged: (v) =>
                  form.setDropdown(() => form.kondisiPenggerak = v),
              ketController: form.ketPenggerak,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Kalkulasi & Kesimpulan',
          icon: Icons.auto_awesome_outlined,
          accent: FormDesign.intakeSungai,
          children: [KondisiSummaryCard(kesimpulan: form.kesimpulanKondisi)],
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../intake_form_provider.dart';
import '../widgets/op_fields.dart';
import '../widgets/op_gps_kondisi.dart';
import '../widgets/operator_theme.dart';

/// Langkah 4: Kondisi fisik (kartu pilihan berwarna) + kesimpulan otomatis.
class Step4Kondisi extends StatelessWidget {
  const Step4Kondisi({super.key});

  Widget _komponen({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String? value,
    required ValueChanged<String?> onChanged,
    required TextEditingController ketController,
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: dark ? OpDark.primary : const Color(0xFF0B6E99)),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 14, fontWeight: FontWeight.w700,
                color: dark ? OpDark.textMain : const Color(0xFF10262E),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        OpKondisiPicker(value: value, onChanged: onChanged),
        const SizedBox(height: 4),
        OpTextField(label: 'Keterangan', controller: ketController, maxLines: 2, hint: 'Cth: cat pelindung terkelupas sebagian'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final form = context.watch<IntakeFormProvider>();
    final dark = Theme.of(context).brightness == Brightness.dark;
    final divider = Divider(height: 28, color: dark ? OpDark.border : const Color(0xFFE4EBEF));
    return Column(
      children: [
        OpSectionCard(
          title: 'Penilaian Komponen Fisik',
          subtitle: 'Ketuk kondisi tiap komponen + isi keterangan',
          icon: Icons.fact_check_outlined,
          accent: OpDark.warn,
          children: [
            _komponen(context: context, icon: Icons.water_rounded, title: 'Bangunan Intake', value: form.kondisiIntake, onChanged: (v) => form.setDropdown(() => form.kondisiIntake = v), ketController: form.ketIntake),
            divider,
            _komponen(context: context, icon: Icons.storage_rounded, title: 'Reservoir', value: form.kondisiReservoir, onChanged: (v) => form.setDropdown(() => form.kondisiReservoir = v), ketController: form.ketReservoir),
            divider,
            _komponen(context: context, icon: Icons.settings_rounded, title: 'Pompa', value: form.kondisiPompa, onChanged: (v) => form.setDropdown(() => form.kondisiPompa = v), ketController: form.ketPompa),
            divider,
            _komponen(context: context, icon: Icons.bolt_rounded, title: 'Penggerak', value: form.kondisiPenggerak, onChanged: (v) => form.setDropdown(() => form.kondisiPenggerak = v), ketController: form.ketPenggerak),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Kalkulasi & Kesimpulan',
          icon: Icons.auto_awesome_outlined,
          accent: OpDark.success,
          children: [KondisiSummaryCard(kesimpulan: form.kesimpulanKondisi)],
        ),
      ],
    );
  }
}

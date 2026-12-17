import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/form_design.dart';
import '../../intake_sungai/widgets/op_gps_kondisi.dart';
import '../sumur_form_provider.dart';

/// Sumur Tab 4: Kondisi 10 komponen fisik + kesimpulan otomatis.
class SumurStep4Kondisi extends StatelessWidget {
  const SumurStep4Kondisi({super.key});

  static const _icons = {
    'Sumur': Icons.circle_outlined,
    'Reservoir': Icons.storage_rounded,
    'Pompa': Icons.settings_rounded,
    'Rumah Pompa': Icons.home_work_outlined,
    'Hidran Umum': Icons.water_drop_outlined,
    'Pipa / Saluran Air Baku': Icons.cable_outlined,
    'Pipa / Saluran JIAT': Icons.cable_outlined,
    'Box Pembagi': Icons.call_split_rounded,
    'Sprinkler': Icons.shower_outlined,
    'Tenaga Penggerak': Icons.bolt_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final form = context.watch<SumurFormProvider>();
    return Column(
      children: [
        OpSectionCard(
          title: 'Penilaian Komponen Fisik',
          subtitle: 'Ketuk kondisi tiap komponen + isi keterangan',
          icon: Icons.fact_check_outlined,
          accent: FormDesign.sumur,
          children: [
            for (var i = 0; i < SumurOptions.kondisiItems.length; i++) ...[
              _item(form, SumurOptions.kondisiItems[i]),
              if (i != SumurOptions.kondisiItems.length - 1)
                const Divider(height: 28),
            ],
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Kalkulasi & Kesimpulan',
          icon: Icons.auto_awesome_outlined,
          accent: FormDesign.sumur,
          children: [KondisiSummaryCard(kesimpulan: form.kesimpulanKondisi)],
        ),
      ],
    );
  }

  Widget _item(SumurFormProvider form, String title) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              _icons[title] ?? Icons.handyman_outlined,
              size: 18,
              color: FormDesign.sumur,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF10262E),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        OpKondisiPicker(
          allowTidakAda: SumurFormProvider.kondisiTidakAda.contains(title),
          value: form.kondisi[title],
          onChanged: (v) => form.setDropdown(() => form.kondisi[title] = v),
        ),
        const SizedBox(height: 4),
        OpTextField(
          label: 'Keterangan',
          controller: form.ketKondisi[title],
          maxLines: 2,
        ),
      ],
    );
  }
}

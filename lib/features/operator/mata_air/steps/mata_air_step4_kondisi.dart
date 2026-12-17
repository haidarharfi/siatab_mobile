import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/form_design.dart';
import '../../intake_sungai/widgets/op_gps_kondisi.dart';
import '../mata_air_form_provider.dart';

/// Mata Air Tab 4: Kondisi 10 komponen + kesimpulan otomatis.
class MataAirStep4Kondisi extends StatelessWidget {
  const MataAirStep4Kondisi({super.key});

  static const _icons = {
    'Broncaptering': Icons.water_rounded,
    'Reservoir': Icons.storage_rounded,
    'Pompa': Icons.settings_rounded,
    'Rumah Pompa': Icons.home_work_outlined,
    'Hidran Umum': Icons.water_drop_outlined,
    'Pipa / Saluran Air Baku': Icons.cable_outlined,
    'Pipa / Saluran Air Tanah': Icons.cable_outlined,
    'Box Pembagi': Icons.call_split_rounded,
    'Sprinkler': Icons.shower_outlined,
    'Penggerak': Icons.bolt_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final form = context.watch<MataAirFormProvider>();
    return Column(
      children: [
        OpSectionCard(
          title: 'Penilaian Komponen Fisik',
          subtitle: 'Ketuk kondisi tiap komponen + isi keterangan',
          icon: Icons.fact_check_outlined,
          accent: FormDesign.mataAir,
          children: [
            for (var i = 0; i < MataAirOptions.kondisiItems.length; i++) ...[
              _item(form, MataAirOptions.kondisiItems[i]),
              if (i != MataAirOptions.kondisiItems.length - 1)
                const Divider(height: 28),
            ],
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Kalkulasi & Kesimpulan',
          icon: Icons.auto_awesome_outlined,
          accent: FormDesign.mataAir,
          children: [KondisiSummaryCard(kesimpulan: form.kesimpulanKondisi)],
        ),
      ],
    );
  }

  Widget _item(MataAirFormProvider form, String title) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              _icons[title] ?? Icons.handyman_outlined,
              size: 18,
              color: FormDesign.mataAir,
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
          allowTidakAda: MataAirFormProvider.kondisiTidakAda.contains(title),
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

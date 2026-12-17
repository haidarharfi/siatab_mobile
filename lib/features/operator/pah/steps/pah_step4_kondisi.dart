import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/form_design.dart';
import '../../intake_sungai/widgets/op_gps_kondisi.dart';
import '../pah_form_provider.dart';

/// PAH Tab 4: Kondisi 7 item fisik + kesimpulan otomatis.
class PahStep4Kondisi extends StatelessWidget {
  const PahStep4Kondisi({super.key});

  static const _icons = {
    'Reservoir': Icons.storage_rounded,
    'Rumah Pompa': Icons.home_work_outlined,
    'Pompa': Icons.settings_rounded,
    'Saringan': Icons.filter_alt_outlined,
    'Hidran Umum': Icons.water_drop_outlined,
    'Pipa / Saluran': Icons.cable_outlined,
    'Tenaga Penggerak': Icons.bolt_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final form = context.watch<PahFormProvider>();
    return Column(
      children: [
        OpSectionCard(
          title: 'Penilaian Komponen Fisik',
          subtitle: 'Ketuk kondisi tiap komponen + isi keterangan',
          icon: Icons.fact_check_outlined,
          accent: FormDesign.pah,
          children: [
            for (var i = 0; i < PahOptions.kondisiItems.length; i++) ...[
              _item(context, form, PahOptions.kondisiItems[i]),
              if (i != PahOptions.kondisiItems.length - 1)
                const Divider(height: 28),
            ],
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Kalkulasi & Kesimpulan',
          icon: Icons.auto_awesome_outlined,
          accent: FormDesign.pah,
          children: [KondisiSummaryCard(kesimpulan: form.kesimpulanKondisi)],
        ),
      ],
    );
  }

  Widget _item(BuildContext context, PahFormProvider form, String title) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              _icons[title] ?? Icons.handyman_outlined,
              size: 18,
              color: FormDesign.pah,
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Color(0xFF10262E),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        OpKondisiPicker(
          allowTidakAda: PahFormProvider.kondisiTidakAda.contains(title),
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

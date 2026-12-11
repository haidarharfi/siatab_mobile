import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/form_design.dart';
import '../mata_air_form_provider.dart';

/// Mata Air Tab 2: Manfaat (air baku + irigasi).
class MataAirStep2Manfaat extends StatelessWidget {
  const MataAirStep2Manfaat({super.key});

  @override
  Widget build(BuildContext context) {
    final form = context.watch<MataAirFormProvider>();
    const dec = TextInputType.numberWithOptions(decimal: true);
    const areas = ['Jawa Timur', 'Jawa Tengah', 'Jawa Barat'];
    const cities = ['Kab. Pacitan', 'Kab. Kediri', 'Kota Surabaya'];
    const kecs = ['Pacitan', 'Kebonagung', 'Arjosari'];
    const kels = ['Sukoharjo', 'Bangunsari', 'Sumberharjo'];
    return Column(
      children: [
        OpSectionCard(
          title: 'Air Baku',
          icon: Icons.water_drop_outlined,
          accent: FormDesign.mataAir,
          children: [
            OpTextField(
              label: 'Jiwa (penerima manfaat)',
              controller: form.jiwa,
              keyboardType: TextInputType.number,
            ),
            OpTextField(
              label: 'Debit (l/detik)',
              controller: form.debitLdt,
              keyboardType: dec,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Daerah Layanan Air Baku',
          icon: Icons.location_on_outlined,
          accent: FormDesign.mataAir,
          children: [
            OpDropdown(
              label: 'Provinsi',
              items: areas,
              value: form.layProv,
              onChanged: (v) => form.setDropdown(() => form.layProv = v),
            ),
            OpDropdown(
              label: 'Kota/Kabupaten',
              items: cities,
              value: form.layKota,
              onChanged: (v) => form.setDropdown(() => form.layKota = v),
            ),
            OpDropdown(
              label: 'Kecamatan',
              items: kecs,
              value: form.layKec,
              onChanged: (v) => form.setDropdown(() => form.layKec = v),
            ),
            OpDropdown(
              label: 'Kelurahan/Desa',
              items: kels,
              value: form.layKel,
              onChanged: (v) => form.setDropdown(() => form.layKel = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Irigasi (Ha)',
          icon: Icons.spa_outlined,
          accent: FormDesign.mataAir,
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
            OpTextField(
              label: 'Suplesi Awal (Ha)',
              controller: form.suplesiAwal,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Suplesi Saat Ini (Ha)',
              controller: form.suplesiSaatIni,
              keyboardType: dec,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Daerah Layanan Irigasi',
          icon: Icons.map_outlined,
          accent: FormDesign.mataAir,
          children: [
            OpDropdown(
              label: 'Provinsi',
              items: areas,
              value: form.irProv,
              onChanged: (v) => form.setDropdown(() => form.irProv = v),
            ),
            OpDropdown(
              label: 'Kota/Kabupaten',
              items: cities,
              value: form.irKota,
              onChanged: (v) => form.setDropdown(() => form.irKota = v),
            ),
            OpDropdown(
              label: 'Kecamatan',
              items: kecs,
              value: form.irKec,
              onChanged: (v) => form.setDropdown(() => form.irKec = v),
            ),
            OpDropdown(
              label: 'Kelurahan/Desa',
              items: kels,
              value: form.irKel,
              onChanged: (v) => form.setDropdown(() => form.irKel = v),
            ),
          ],
        ),
      ],
    );
  }
}

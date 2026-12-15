import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/form_design.dart';
import '../mata_air_form_provider.dart';
import '../../shared/region_cascade_fields.dart';

/// Mata Air Tab 2: Manfaat (air baku + irigasi).
class MataAirStep2Manfaat extends StatelessWidget {
  const MataAirStep2Manfaat({super.key});

  @override
  Widget build(BuildContext context) {
    final form = context.watch<MataAirFormProvider>();
    const dec = TextInputType.numberWithOptions(decimal: true);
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
            RegionCascadeFields(
              provinsi: form.layProv,
              kota: form.layKota,
              kecamatan: form.layKec,
              kelurahan: form.layKel,
              onChanged: (prov, kota, kec, kel) => form.setDropdown(() {
                form
                  ..layProv = prov
                  ..layKota = kota
                  ..layKec = kec
                  ..layKel = kel;
              }),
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
            RegionCascadeFields(
              provinsi: form.irProv,
              kota: form.irKota,
              kecamatan: form.irKec,
              kelurahan: form.irKel,
              onChanged: (prov, kota, kec, kel) => form.setDropdown(() {
                form
                  ..irProv = prov
                  ..irKota = kota
                  ..irKec = kec
                  ..irKel = kel;
              }),
            ),
          ],
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/form_design.dart';
import '../embung_form_provider.dart';

/// Embung Tab 2: Data Teknis (tampungan waduk kecil).
class EmbungStep2Teknis extends StatelessWidget {
  const EmbungStep2Teknis({super.key});

  @override
  Widget build(BuildContext context) {
    final form = context.watch<EmbungFormProvider>();
    const dec = TextInputType.numberWithOptions(decimal: true);
    return Column(
      children: [
        OpSectionCard(
          title: 'Data Teknis Utama',
          icon: Icons.engineering_outlined,
          accent: FormDesign.embung,
          children: [
            OpDropdown(
              label: 'Tipe Embung',
              items: EmbungOptions.tipeEmbung,
              value: form.tipeEmbung,
              onChanged: (v) => form.setDropdown(() => form.tipeEmbung = v),
            ),
            OpTextField(
              label: 'Keterangan Tipe Embung',
              controller: form.ketTipe,
            ),
            OpDropdown(
              label: 'Informasi Embung',
              items: EmbungOptions.infoEmbung,
              value: form.infoEmbung,
              onChanged: (v) => form.setDropdown(() => form.infoEmbung = v),
            ),
            OpDropdown(
              label: 'Sumber Air',
              items: EmbungOptions.sumberAir,
              value: form.sumberAir,
              onChanged: (v) => form.setDropdown(() => form.sumberAir = v),
            ),
            OpTextField(
              label: 'Tinggi Embung (m)',
              controller: form.tinggi,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Panjang Tubuh (m)',
              controller: form.panjangTubuh,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Kapasitas (Volume) (m³)',
              controller: form.kapasitas,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Elevasi Dasar Sungai/Hilir (mdpl)',
              controller: form.elevDasarHilir,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Elevasi Dasar Pondasi (mdpl)',
              controller: form.elevDasarPondasi,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Luas Genangan (ha)',
              controller: form.luasGenangan,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Elevasi Puncak (mdpl)',
              controller: form.elevPuncak,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Lebar Puncak (m)',
              controller: form.lebarPuncak,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Panjang Puncak (m)',
              controller: form.panjangPuncak,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Kemiringan Lereng Hulu (1:x)',
              controller: form.lerengHulu,
              hint: 'cth: 1:2',
            ),
            OpTextField(
              label: 'Kemiringan Lereng Hilir (1:x)',
              controller: form.lerengHilir,
              hint: 'cth: 1:2.5',
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Inlet',
          icon: Icons.login_rounded,
          accent: FormDesign.embung,
          children: [
            OpTextField(
              label: 'Jumlah Anak Sungai',
              controller: form.jmlAnakSungai,
              keyboardType: TextInputType.number,
            ),
            OpTextField(
              label: 'Jumlah Mata Air',
              controller: form.jmlMataAir,
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Outlet',
          icon: Icons.logout_rounded,
          accent: FormDesign.embung,
          children: [
            OpDropdown(
              label: 'Jenis Pintu',
              items: EmbungOptions.jenisPintu,
              value: form.jenisPintu,
              onChanged: (v) => form.setDropdown(() => form.jenisPintu = v),
            ),
            OpTextField(
              label: 'Jumlah Outlet',
              controller: form.jmlOutlet,
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Konservasi (Muka Air & Daya Tampung)',
          icon: Icons.waves_rounded,
          accent: FormDesign.embung,
          children: [
            OpTextField(
              label: 'Elevasi MAB (mdpl)',
              controller: form.mab,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Elevasi MAN (mdpl)',
              controller: form.man,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Elevasi MAM (mdpl)',
              controller: form.mam,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Volume Tampungan MAB (m³)',
              controller: form.volMab,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Volume Tampungan MAN (m³)',
              controller: form.volMan,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Volume Tampungan MAM (m³)',
              controller: form.volMam,
              keyboardType: dec,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Pelimpah (Spillway)',
          icon: Icons.waterfall_chart_outlined,
          accent: FormDesign.embung,
          children: [
            OpDropdown(
              label: 'Tipe Pelimpah',
              items: EmbungOptions.tipePelimpah,
              value: form.tipePelimpah,
              onChanged: (v) => form.setDropdown(() => form.tipePelimpah = v),
            ),
            OpTextField(
              label: 'Elevasi Mercu (mdpl)',
              controller: form.elevMercu,
              keyboardType: dec,
            ),
            OpTextField(
              label: 'Panjang Mercu (m)',
              controller: form.panjangMercu,
              keyboardType: dec,
            ),
          ],
        ),
      ],
    );
  }
}

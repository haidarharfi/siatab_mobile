import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../intake_sungai/widgets/op_fields.dart';
import '../../shared/form_design.dart';
import '../embung_form_provider.dart';

/// Embung Tab 3: Manfaat (pokok + sekunder + 4 daftar dinamis lokal).
class EmbungStep3Manfaat extends StatelessWidget {
  const EmbungStep3Manfaat({super.key});

  Future<void> _tambahItem(
    BuildContext context,
    EmbungFormProvider form,
    List<ManfaatItem> list,
    String judul,
    String labelNilai,
    String satuan,
  ) async {
    final namaC = TextEditingController();
    final nilaiC = TextEditingController();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          20 + MediaQuery.of(sheetContext).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(judul, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            TextField(
              controller: namaC,
              decoration: const InputDecoration(
                labelText: 'Nama daerah / layanan *',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nilaiC,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: '$labelNilai ($satuan) *'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                if (namaC.text.trim().isEmpty || nilaiC.text.trim().isEmpty) {
                  ScaffoldMessenger.of(sheetContext).showSnackBar(
                    const SnackBar(
                      content: Text('Nama dan nilai wajib diisi.'),
                    ),
                  );
                  return;
                }
                Navigator.of(sheetContext).pop(true);
              },
              child: const Text('Tambah'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      form.tambahManfaat(list, namaC.text.trim(), nilaiC.text.trim(), satuan);
    }
  }

  @override
  Widget build(BuildContext context) {
    final form = context.watch<EmbungFormProvider>();
    const dec = TextInputType.numberWithOptions(decimal: true);
    return Column(
      children: [
        OpSectionCard(
          title: 'Manfaat Pokok',
          icon: Icons.spa_outlined,
          accent: FormDesign.embung,
          children: [
            OpTextField(
              label: 'Layanan Irigasi (Ha)',
              controller: form.irigasiHa,
              keyboardType: dec,
              hint: 'Cakupan sawah/kebun',
            ),
            OpTextField(
              label: 'Penyediaan Air Baku (l/detik)',
              controller: form.airBakuLdt,
              keyboardType: dec,
            ),
          ],
        ),
        const SizedBox(height: 12),
        OpSectionCard(
          title: 'Pemanfaatan Sekunder',
          subtitle: 'Centang yang sesuai',
          icon: Icons.checklist_rounded,
          accent: FormDesign.embung,
          children: [
            _CheckRow(
              title: 'Ternak',
              value: form.manfaatTernak,
              onChanged: (v) => form.setManfaatSekunder(
                () => form.manfaatTernak = v ?? false,
              ),
            ),
            _CheckRow(
              title: 'Pariwisata',
              value: form.manfaatPariwisata,
              onChanged: (v) => form.setManfaatSekunder(
                () => form.manfaatPariwisata = v ?? false,
              ),
            ),
            _CheckRow(
              title: 'Perikanan',
              value: form.manfaatPerikanan,
              onChanged: (v) => form.setManfaatSekunder(
                () => form.manfaatPerikanan = v ?? false,
              ),
            ),
            OpTextField(
              label: 'Fungsi Lainnya',
              controller: form.fungsiLain,
              hint: 'Tuliskan fungsi lain bila ada',
            ),
          ],
        ),
        const SizedBox(height: 12),
        _DynamicListCard(
          title: 'Daftar Irigasi Baku',
          items: form.irigasiBaku,
          satuan: 'Ha',
          emptyHint: 'Belum ada daerah irigasi baku',
          onAdd: () => _tambahItem(
            context,
            form,
            form.irigasiBaku,
            'Tambah Daerah Irigasi Baku',
            'Luas',
            'Ha',
          ),
          onDelete: (id) => form.hapusManfaat(form.irigasiBaku, id),
        ),
        const SizedBox(height: 12),
        _DynamicListCard(
          title: 'Daftar Irigasi Potensial',
          items: form.irigasiPotensial,
          satuan: 'Ha',
          emptyHint: 'Belum ada daerah irigasi potensial',
          onAdd: () => _tambahItem(
            context,
            form,
            form.irigasiPotensial,
            'Tambah Daerah Irigasi Potensial',
            'Luas',
            'Ha',
          ),
          onDelete: (id) => form.hapusManfaat(form.irigasiPotensial, id),
        ),
        const SizedBox(height: 12),
        _DynamicListCard(
          title: 'Daftar Irigasi Fungsional',
          items: form.irigasiFungsional,
          satuan: 'Ha',
          emptyHint: 'Belum ada daerah irigasi fungsional',
          onAdd: () => _tambahItem(
            context,
            form,
            form.irigasiFungsional,
            'Tambah Daerah Irigasi Fungsional',
            'Luas',
            'Ha',
          ),
          onDelete: (id) => form.hapusManfaat(form.irigasiFungsional, id),
        ),
        const SizedBox(height: 12),
        _DynamicListCard(
          title: 'Daftar Layanan Air Baku',
          items: form.layananAirBaku,
          satuan: 'l/dtk',
          emptyHint: 'Belum ada layanan air baku',
          onAdd: () => _tambahItem(
            context,
            form,
            form.layananAirBaku,
            'Tambah Layanan Air Baku',
            'Debit',
            'l/dtk',
          ),
          onDelete: (id) => form.hapusManfaat(form.layananAirBaku, id),
        ),
      ],
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF6F9FB),
        borderRadius: BorderRadius.circular(12),
      ),
      child: CheckboxListTile(
        value: value,
        onChanged: onChanged,
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(0xFF10262E),
          ),
        ),
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

class _DynamicListCard extends StatelessWidget {
  const _DynamicListCard({
    required this.title,
    required this.items,
    required this.satuan,
    required this.emptyHint,
    required this.onAdd,
    required this.onDelete,
  });

  final String title;
  final List<ManfaatItem> items;
  final String satuan;
  final String emptyHint;
  final VoidCallback onAdd;
  final void Function(String id) onDelete;

  @override
  Widget build(BuildContext context) {
    return OpSectionCard(
      title: title,
      subtitle: items.isEmpty ? emptyHint : '${items.length} item',
      icon: Icons.list_alt_outlined,
      accent: FormDesign.embung,
      children: [
        for (final item in items)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF6F9FB),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.nama,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF10262E),
                        ),
                      ),
                      Text(
                        '${item.nilai} ${item.satuan}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF7B93A0),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 19,
                    color: Color(0xFFD64545),
                  ),
                  onPressed: () => onDelete(item.id),
                ),
              ],
            ),
          ),
        OutlinedButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Tambah'),
        ),
      ],
    );
  }
}

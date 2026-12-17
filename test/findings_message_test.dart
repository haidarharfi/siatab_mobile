import 'package:flutter_test/flutter_test.dart';
import 'package:siatab_mobile/models/infra_quality.dart';

void main() {
  const fields = [
    RequiredField(
      key: 'nama_sumur_new',
      label: 'Nama Sumur',
      group: '1. Info Dasar',
      kind: 'text',
    ),
    RequiredField(
      key: 'status_operasi',
      label: 'Status Operasi',
      group: '2. Kondisi',
      kind: 'select',
    ),
    RequiredField(
      key: 'detail.kondisi_pompa',
      label: 'Kondisi Pompa',
      group: '2. Kondisi',
      kind: 'select',
    ),
    RequiredField(
      key: 'debit',
      label: 'Debit',
      group: '3. Teknis',
      kind: 'number',
    ),
  ];
  const anomaly = Anomaly(
    id: 'operasi_rusak_berat',
    severity: AnomalySeverity.orange,
    title: 'Operasi tapi kondisi rusak berat',
    description: 'Salah satu nilai perlu dikoreksi.',
    fields: ['status_operasi', 'kondisi_pompa'],
  );

  test('pesan temuan sama formatnya dengan website', () {
    final report = computeCompleteness({
      'nama_sumur_new': 'Sumur A',
      'status_operasi': 'Beroperasi',
      'detail': {'kondisi_pompa': 'Rusak Berat'},
      'grouped_files': <dynamic>[],
    }, fields);
    expect(findingsSummary([anomaly], report), '1 anomali · 2 kolom kosong');
    expect(
      composeFindingsMessage([anomaly], report, fields),
      'Mohon dilengkapi / diperbaiki:\n'
      '\n'
      'ANOMALI\n'
      '1. Operasi tapi kondisi rusak berat (Status Operasi, Kondisi Pompa): '
      'Salah satu nilai perlu dikoreksi.\n'
      '\n'
      'KOLOM KOSONG (2)\n'
      '- Teknis: Debit\n'
      '- Dokumentasi: Aset Foto\n'
      '\n'
      '$findingsFillHint',
    );
  });

  test('tanpa temuan tombol tidak tampil', () {
    expect(hasFindings(const [], null), isFalse);
    expect(findingsSummary(const [], null), '');
  });

  test('hanya anomali: tidak ada bagian kolom kosong', () {
    final msg = composeFindingsMessage([anomaly], null, fields);
    expect(msg, isNot(contains('KOLOM KOSONG')));
    expect(msg, isNot(contains(findingsFillHint)));
  });
}

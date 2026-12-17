import 'package:flutter_test/flutter_test.dart';
import 'package:siatab_mobile/models/balai_summary.dart';
import 'package:siatab_mobile/models/water_asset.dart';

void main() {
  test(
    'classifies operational status into simplified Aktif and Belum Aktif groups',
    () {
      expect(
        BalaiSummary.classifyOperational('Operasi'),
        OperationalGroup.aktif,
      );
      expect(BalaiSummary.classifyOperational('Aktif'), OperationalGroup.aktif);
      expect(
        BalaiSummary.classifyOperational('Tidak Operasi'),
        OperationalGroup.belumAktif,
      );
      expect(
        BalaiSummary.classifyOperational('Belum Operasi'),
        OperationalGroup.belumAktif,
      );
      expect(
        BalaiSummary.classifyOperational('Rusak'),
        OperationalGroup.belumAktif,
      );
      expect(
        BalaiSummary.classifyOperational('Rehabilitasi'),
        OperationalGroup.belumAktif,
      );
      expect(
        BalaiSummary.classifyOperational('Data Lama'),
        OperationalGroup.belumAktif,
      );
      expect(
        BalaiSummary.classifyOperational(null),
        OperationalGroup.belumAktif,
      );
    },
  );

  test('aggregates per balai including sumur debit and fungsi counts', () {
    final assets = <WaterAsset>[
      const WaterAsset(
        id: 'sumur-1',
        category: AssetCategory.sumur,
        name: 'Sumur A',
        lat: -6.1,
        lng: 106.1,
        statusOperasi: 'Operasi',
        debitPompa: 5,
        luasLayananAwal: 10,
        luasLayananSaatIni: 12,
        fungsiSumur: 'Campuran',
        balai: 'BWS X',
      ),
      const WaterAsset(
        id: 'sumur-2',
        category: AssetCategory.sumur,
        name: 'Sumur B',
        lat: -6.2,
        lng: 106.2,
        statusOperasi: 'Tidak Operasi',
        debit: 3,
        fungsiSumur: 'Irigasi JIAT',
        balai: 'BWS X',
      ),
      const WaterAsset(
        id: 'mataAir-3',
        category: AssetCategory.mataAir,
        name: 'Mata Air C',
        lat: -6.3,
        lng: 106.3,
        statusOperasi: 'Rusak',
        balai: 'BWS X',
      ),
      const WaterAsset(
        id: 'sumur-4',
        category: AssetCategory.sumur,
        name: 'Sumur D',
        lat: -7.1,
        lng: 107.1,
        statusOperasi: 'Belum Operasi',
        fungsiSumur: 'Air Baku',
        balai: 'BWS Y',
      ),
    ];

    final summaries = BalaiSummary.fromAssets(assets);
    expect(summaries, hasLength(2));

    final x = summaries.first;
    expect(x.name, 'BWS X');
    expect(x.total, 3);
    expect(x.aktif, 1);
    expect(x.belumAktif, 2);
    expect(x.countOf(AssetCategory.sumur), 2);
    expect(x.countOf(AssetCategory.mataAir), 1);
    expect(x.sumurTotal, 2);
    expect(x.sumurWithDebit, 2);
    expect(x.debitPompa, 8);
    expect(x.luasLayananAwal, 10);
    expect(x.luasLayananSaatIni, 12);
    expect(x.jiatCount, 2);
    expect(x.airBakuCount, 1);
    expect(x.campuranCount, 1);
    expect(x.hasCoordinates, isTrue);

    final y = summaries.last;
    expect(y.name, 'BWS Y');
    expect(y.aktif, 0);
    expect(y.belumAktif, 1);
    expect(y.airBakuCount, 1);
  });

  test('groups assets without balai name as Tanpa Balai', () {
    final summaries = BalaiSummary.fromAssets([
      const WaterAsset(
        id: 'pah-1',
        category: AssetCategory.pahAbsah,
        name: 'PAH',
        lat: 0,
        lng: 0,
        statusOperasi: 'Operasi',
      ),
    ]);
    expect(summaries.single.name, 'Tanpa Balai');
  });
}

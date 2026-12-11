import 'water_asset.dart';

/// Kelompok status operasi sederhana yang digunakan di seluruh aplikasi:
/// hanya `Aktif` dan `Belum Aktif`.
enum OperationalGroup { aktif, belumAktif }

extension OperationalGroupInfo on OperationalGroup {
  String get label => switch (this) {
    OperationalGroup.aktif => 'Aktif',
    OperationalGroup.belumAktif => 'Belum Aktif',
  };
}

/// Ringkasan aset satu Balai Wilayah Sungai (BWS).
class BalaiSummary {
  const BalaiSummary({
    required this.name,
    required this.total,
    required this.aktif,
    required this.belumAktif,
    required this.categoryCounts,
    required this.sumurTotal,
    required this.sumurWithDebit,
    required this.debitPompa,
    required this.luasLayananAwal,
    required this.luasLayananSaatIni,
    required this.jiatCount,
    required this.airBakuCount,
    required this.campuranCount,
    required this.lat,
    required this.lng,
  });

  final String name;
  final int total;
  final int aktif;
  final int belumAktif;
  final Map<AssetCategory, int> categoryCounts;

  final int sumurTotal;
  final int sumurWithDebit;
  final double debitPompa;
  final double luasLayananAwal;
  final double luasLayananSaatIni;
  final int jiatCount;
  final int airBakuCount;
  final int campuranCount;

  /// Titik representatif (rata-rata koordinat valid) untuk pratinjau mini.
  final double? lat;
  final double? lng;

  int countOf(AssetCategory category) => categoryCounts[category] ?? 0;

  bool get hasCoordinates => lat != null && lng != null;

  static OperationalGroup classifyOperational(String? raw) {
    final s = (raw ?? '').trim().toLowerCase();
    if (s.isEmpty) return OperationalGroup.belumAktif;
    if (s.contains('tidak') ||
        s.contains('belum') ||
        s.contains('non') ||
        s.contains('rehabilitasi') ||
        s.contains('rusak') ||
        s.contains('lama')) {
      return OperationalGroup.belumAktif;
    }
    if (s.contains('operasi') || s.contains('beroperasi') || s == 'aktif') {
      return OperationalGroup.aktif;
    }
    return OperationalGroup.belumAktif;
  }

  static String balaiNameOf(WaterAsset asset) {
    final name = (asset.balai ?? '').trim();
    return name.isEmpty ? 'Tanpa Balai' : name;
  }

  static List<BalaiSummary> fromAssets(Iterable<WaterAsset> assets) {
    final groups = <String, List<WaterAsset>>{};
    for (final asset in assets) {
      groups.putIfAbsent(balaiNameOf(asset), () => []).add(asset);
    }

    final summaries =
        groups.entries.map((entry) {
          var aktif = 0;
          var belumAktif = 0;
          final categoryCounts = <AssetCategory, int>{
            for (final category in AssetCategory.values) category: 0,
          };

          var sumurTotal = 0;
          var sumurWithDebit = 0;
          var debitPompa = 0.0;
          var luasAwal = 0.0;
          var luasSaatIni = 0.0;
          var jiat = 0;
          var airBaku = 0;
          var campuran = 0;
          var latSum = 0.0;
          var lngSum = 0.0;
          var coordinateCount = 0;

          for (final asset in entry.value) {
            categoryCounts[asset.category] =
                (categoryCounts[asset.category] ?? 0) + 1;

            switch (classifyOperational(asset.statusOperasi)) {
              case OperationalGroup.aktif:
                aktif++;
              case OperationalGroup.belumAktif:
                belumAktif++;
            }

            if (asset.hasValidCoordinates) {
              latSum += asset.lat;
              lngSum += asset.lng;
              coordinateCount++;
            }

            if (asset.category == AssetCategory.sumur) {
              sumurTotal++;
              if (asset.debitPompa != null || asset.debit != null) {
                sumurWithDebit++;
              }
              debitPompa += asset.debitPompa ?? asset.debit ?? 0;
              luasAwal += asset.luasLayananAwal ?? 0;
              luasSaatIni += asset.luasLayananSaatIni ?? 0;

              final fungsi = (asset.fungsiSumur ?? '').toLowerCase();
              final isCampuran = fungsi.contains('campuran');
              final isJiat =
                  fungsi.contains('jiat') || fungsi.contains('irigasi');
              final isAirBaku =
                  fungsi.contains('air baku') ||
                  fungsi.contains('baku') ||
                  fungsi.contains('spab') ||
                  fungsi.contains('spam');

              if (isCampuran || isJiat) jiat++;
              if (isCampuran || isAirBaku) airBaku++;
              if (isCampuran) campuran++;
            }
          }

          return BalaiSummary(
            name: entry.key,
            total: entry.value.length,
            aktif: aktif,
            belumAktif: belumAktif,
            categoryCounts: Map.unmodifiable(categoryCounts),
            sumurTotal: sumurTotal,
            sumurWithDebit: sumurWithDebit,
            debitPompa: debitPompa,
            luasLayananAwal: luasAwal,
            luasLayananSaatIni: luasSaatIni,
            jiatCount: jiat,
            airBakuCount: airBaku,
            campuranCount: campuran,
            lat: coordinateCount == 0 ? null : latSum / coordinateCount,
            lng: coordinateCount == 0 ? null : lngSum / coordinateCount,
          );
        }).toList()..sort((a, b) {
          final byTotal = b.total.compareTo(a.total);
          if (byTotal != 0) return byTotal;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });

    return summaries;
  }
}

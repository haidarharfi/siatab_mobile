import 'package:flutter/material.dart';

import '../../../data/auth_service.dart';
import '../intake_sungai/intake_form_provider.dart' show IntakeOptions;
import '../shared/dokumen_mixin.dart';

/// Opsi dropdown khusus Sumur (acuan spek sumur).
class SumurOptions {
  SumurOptions._();

  static const fungsiSumur = ['Air Baku', 'Irigasi JIAT', 'Campuran'];
  static const jenisSumur = [
    'Sumur Bor',
    'Sumur Gali',
    'Sumur Resapan',
    'Lainnya',
  ];
  static const jenisPipa = ['PVC', 'Besi', 'Stainless', 'Lainnya'];
  static const jenisScreen = [
    'Pipa Berlubang',
    'Wire Screen',
    'Slotted',
    'Lainnya',
  ];
  static const statusPemeliharaan = ['Rutin', 'Berkala', 'Belum Pernah'];
  static const indexPertanaman = ['IP100', 'IP200', 'IP300'];
  static const sumberDaya = ['Listrik PLN', 'Genset', 'Solar Cell', 'Lainnya'];
  static const jenisMonitoring = ['Telemetri IoT', 'Manual Logger', 'Lainnya'];

  static const kondisiItems = [
    'Sumur',
    'Reservoir',
    'Pompa',
    'Rumah Pompa',
    'Hidran Umum',
    'Pipa / Saluran Air Baku',
    'Pipa / Saluran JIAT',
    'Box Pembagi',
    'Sprinkler',
    'Tenaga Penggerak',
  ];

  static const docKategori = [
    'Aset Foto',
    'Aset Video',
    'Logbor',
    'Skema Bangunan',
    'Skema Irigasi',
    'Geojson',
    'Media Lain',
    'Detail Sebelum Rehab',
    'Detail Item Rehab',
    'Data Teknis Sumur',
  ];
}

/// State terpusat wizard "Tambah Data Air Tanah — Sumur" (5 tab).
/// Murni UI state + draft lokal (belum ada submit API).
class SumurFormProvider extends ChangeNotifier with DokumenMixin {
  SumurFormProvider({AuthService? auth})
    : _lockedBalai = auth?.isOperator == true ? auth?.balaiNama : null {
    namaBalai = _lockedBalai;
  }

  final String? _lockedBalai;

  bool get balaiLocked => _lockedBalai != null;

  // ---- Tab 1: info dasar ----
  final kodeIntegrasi = TextEditingController(text: 'Auto dari sistem');
  final kodeMonev = TextEditingController();
  final kodeSumur = TextEditingController();
  final namaSumur = TextEditingController(text: 'SUMUR');
  final keteranganOperasi = TextEditingController();
  final nomorPerpres = TextEditingController();
  final tglLabel = TextEditingController();
  final lat = TextEditingController();
  final lng = TextEditingController();
  final elevasi = TextEditingController();

  String? fungsiSumur;
  String? statusPekerjaan;
  String? statusOperasi;
  String? taggingProject;
  String? jenisSumur;
  DateTime? tglMulaiOperasi;

  String? namaBalai;
  String? namaWs;
  String? namaCat;
  String? namaDas;
  String? kewenangan;
  String? lintasKewenangan;

  String? provinsi;
  String? kota;
  String? kecamatan;
  String? kelurahan;

  // ---- Tab 2: manfaat ----
  final debitOptimum = TextEditingController();
  final debitPompa = TextEditingController();
  final debitReserve = TextEditingController();
  final jiwa = TextEditingController();
  final luasDiAwal = TextEditingController();
  final luasDiSaatIni = TextEditingController();
  final namaDI = TextEditingController();

  // ---- Tab 3: teknis ----
  final kedalamanSumur = TextEditingController();
  String? jenisPipa;
  final kedalamanScreen = TextEditingController();
  final panjangScreen = TextEditingController();
  final tahunMulai = TextEditingController();
  final tahunSelesai = TextEditingController();
  String? jenisScreen;
  String? statusPemeliharaan;
  final tahunPemeliharaan = TextEditingController();
  String? indexPertanaman;
  final luasBaku1 = TextEditingController();
  final luasBaku2 = TextEditingController();
  final luasBaku3 = TextEditingController();
  String? jenisPompa;
  final headPompa = TextEditingController();
  final kedalamanPompa = TextEditingController();
  String? sumberDaya;
  final biayaBulanan = TextEditingController();
  final statusTanah = TextEditingController();
  final luasBangunan = TextEditingController();
  final panjJaringanAB = TextEditingController();
  final reservoar = TextEditingController();
  final hidran = TextEditingController();
  final panjJaringanJIAT = TextEditingController();
  final boxBagi = TextEditingController();
  final sprinkler = TextEditingController();
  final namaLembaga = TextEditingController();
  String? jenisMonitoring;

  // ---- Tab 4: kondisi (10 komponen) ----
  final Map<String, String?> kondisi = {
    for (final item in SumurOptions.kondisiItems) item: null,
  };
  final Map<String, TextEditingController> ketKondisi = {
    for (final item in SumurOptions.kondisiItems) item: TextEditingController(),
  };

  String get kesimpulanKondisi {
    final rated = kondisi.values.where((v) => v != null).toList();
    if (rated.isEmpty) return 'Belum dinilai';
    if (rated.any((v) => v == 'Rusak Berat'))
      return 'Rusak Berat — Perlu Penanganan Segera';
    if (rated.any((v) => v == 'Rusak Ringan')) {
      return 'Perlu Pemeliharaan';
    }
    if (rated.length == SumurOptions.kondisiItems.length &&
        rated.every((v) => v == 'Baik')) {
      return 'Berfungsi Baik';
    }
    return 'Sebagian belum dinilai';
  }

  // ---- Tab 5: kualitas + akuifer + muka air + info + dokumen ----
  String? bakuMutu;
  final ph = TextEditingController();
  final temperatur = TextEditingController();
  final tds = TextEditingController();
  final salinitas = TextEditingController();
  final konduktivitas = TextEditingController();
  final storativitas = TextEditingController();
  final transmisivitas = TextEditingController();
  final swl = TextEditingController();
  final dwl = TextEditingController();
  final instansi = TextEditingController();
  String? sumberDana;
  final kodeBmn = TextEditingController();
  String? diopkanOleh;
  String? serahTerima;

  @override
  List<String> get docCategories => SumurOptions.docKategori;

  @override
  double? get latNum => double.tryParse(lat.text.trim());

  @override
  double? get lngNum => double.tryParse(lng.text.trim());

  /// Kategori bergambar (dapat tombol Kamera/Galeri).
  static bool isFotoKategori(String kategori) =>
      kategori.toLowerCase().contains('foto');

  static bool isVideoKategori(String kategori) =>
      kategori.toLowerCase().contains('video');

  static bool isGeojsonKategori(String kategori) =>
      kategori.toLowerCase().contains('geojson');

  void setDropdown(void Function() apply) {
    apply();
    notifyListeners();
  }

  void setTanggal(DateTime? value) {
    tglMulaiOperasi = value;
    tglLabel.text = value == null
        ? ''
        : '${value.day}/${value.month}/${value.year}';
    notifyListeners();
  }

  @override
  void dispose() {
    for (final c in [
      kodeIntegrasi,
      kodeMonev,
      kodeSumur,
      namaSumur,
      keteranganOperasi,
      nomorPerpres,
      tglLabel,
      lat,
      lng,
      elevasi,
      debitOptimum,
      debitPompa,
      debitReserve,
      jiwa,
      luasDiAwal,
      luasDiSaatIni,
      namaDI,
      kedalamanSumur,
      kedalamanScreen,
      panjangScreen,
      tahunMulai,
      tahunSelesai,
      tahunPemeliharaan,
      luasBaku1,
      luasBaku2,
      luasBaku3,
      headPompa,
      kedalamanPompa,
      biayaBulanan,
      statusTanah,
      luasBangunan,
      panjJaringanAB,
      reservoar,
      hidran,
      panjJaringanJIAT,
      boxBagi,
      sprinkler,
      namaLembaga,
      ph,
      temperatur,
      tds,
      salinitas,
      konduktivitas,
      storativitas,
      transmisivitas,
      swl,
      dwl,
      instansi,
      kodeBmn,
      ...ketKondisi.values,
    ]) {
      c.dispose();
    }
    super.dispose();
  }
}

/// Re-export opsi umum agar step tidak import provider intake langsung.
class SumurCommon {
  SumurCommon._();
  static const statusPekerjaan = IntakeOptions.statusPekerjaan;
  static const statusOperasi = IntakeOptions.statusOperasi;
  static const tagging = IntakeOptions.taggingProject;
  static const balai = IntakeOptions.namaBalai;
  static const ws = IntakeOptions.namaWs;
  static const das = IntakeOptions.namaDas;
  static const kewenangan = IntakeOptions.kewenangan;
  static const lintas = IntakeOptions.lintasKewenangan;
  static const opOleh = IntakeOptions.diopkanOleh;
  static const serah = IntakeOptions.statusSerahTerima;
  static const dana = IntakeOptions.sumberDana;
}

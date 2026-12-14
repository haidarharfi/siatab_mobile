import 'package:flutter/material.dart';

import '../../../data/auth_service.dart';
import '../intake_sungai/intake_form_provider.dart' show IntakeOptions;
import '../shared/dokumen_mixin.dart';

/// Opsi dropdown khusus Mata Air (acuan spek mata air).
class MataAirOptions {
  MataAirOptions._();

  static const kondisiItems = [
    'Broncaptering',
    'Reservoir',
    'Pompa',
    'Rumah Pompa',
    'Hidran Umum',
    'Pipa / Saluran Air Baku',
    'Pipa / Saluran Air Tanah',
    'Box Pembagi',
    'Sprinkler',
    'Penggerak',
  ];

  static const sistemJaringan = ['Terbuka', 'Tertutup'];

  static const bulan = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static const bakuMutu = ['Kelas I', 'Kelas II', 'Kelas III', 'Kelas IV'];

  static const sumberDana = ['APBN', 'APBD', 'DAK', 'Swasta', 'Lainnya'];
}

/// State terpusat wizard "Tambah Data Air Tanah — Mata Air" (5 tab).
/// Murni UI state + draft lokal (belum ada submit API).
class MataAirFormProvider extends ChangeNotifier with DokumenMixin {
  MataAirFormProvider({AuthService? auth})
    : _lockedBalai = auth?.isOperator == true ? auth?.balaiNama : null {
    namaBalai = _lockedBalai;
  }

  final String? _lockedBalai;

  bool get balaiLocked => _lockedBalai != null;

  // ---- Tab 1: info dasar ----
  final kodeIntegrasi = TextEditingController(text: 'Auto dari sistem');
  final namaMataAir = TextEditingController();
  final namaSistem = TextEditingController();
  final namaObjek = TextEditingController();
  final keteranganOperasi = TextEditingController();
  final nomorPerpres = TextEditingController();
  final tglLabel = TextEditingController();
  final lat = TextEditingController();
  final lng = TextEditingController();
  final elevasi = TextEditingController();

  String? statusPekerjaan;
  String? statusOperasi;
  String? taggingProject;
  String? jenisSistem;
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
  final jiwa = TextEditingController();
  final debitLdt = TextEditingController();
  String? layProv;
  String? layKota;
  String? layKec;
  String? layKel;
  final luasDiAwal = TextEditingController();
  final luasDiSaatIni = TextEditingController();
  final suplesiAwal = TextEditingController();
  final suplesiSaatIni = TextEditingController();
  String? irProv;
  String? irKota;
  String? irKec;
  String? irKel;

  // ---- Tab 3: teknis ----
  final luasDta = TextEditingController();
  final kapasitasTampungan = TextEditingController();
  String? sistemPengambilan;
  final tahunMulai = TextEditingController();
  final tahunSelesai = TextEditingController();
  final tahunRehab = TextEditingController();
  String? serahTerima;
  final statusTanah = TextEditingController();
  final luasBangunan = TextEditingController();
  String? jenisPompa;
  final headPompa = TextEditingController();
  final debitDimanfaatkan = TextEditingController();
  final debitSesaat = TextEditingController();
  final debitKemarau = TextEditingController();
  final debitHujan = TextEditingController();
  final panjJaringanAB = TextEditingController();
  final reservoar = TextEditingController();
  final hidran = TextEditingController();
  final panjJaringanIr = TextEditingController();
  String? sistemJaringan;
  final boxBagi = TextEditingController();
  final sprinkler = TextEditingController();
  String? mt1;
  String? mt2;
  String? mt3;
  final namaLembaga = TextEditingController();
  final legalitas = TextEditingController();
  final tahunBerdiri = TextEditingController();
  final kontak = TextEditingController();

  // ---- Tab 4: kondisi (10 komponen) ----
  final Map<String, String?> kondisi = {
    for (final item in MataAirOptions.kondisiItems) item: null,
  };
  final Map<String, TextEditingController> ketKondisi = {
    for (final item in MataAirOptions.kondisiItems)
      item: TextEditingController(),
  };

  String get kesimpulanKondisi {
    final rated = kondisi.values.where((v) => v != null).toList();
    if (rated.isEmpty) return 'Belum dinilai';
    if (rated.any((v) => v == 'Rusak Berat'))
      return 'Rusak Berat — Perlu Penanganan Segera';
    if (rated.any((v) => v == 'Rusak Ringan')) {
      return 'Perlu Pemeliharaan';
    }
    if (rated.length == MataAirOptions.kondisiItems.length &&
        rated.every((v) => v == 'Baik')) {
      return 'Berfungsi Baik';
    }
    return 'Sebagian belum dinilai';
  }

  // ---- Tab 5: info lain + kualitas air ----
  final litologi = TextEditingController();
  final instansi = TextEditingController();
  String? sumberDana;
  final kodeBmn = TextEditingController();
  String? diopkanOleh;
  String? bakuMutu;
  final ph = TextEditingController();
  final temperatur = TextEditingController();
  final tds = TextEditingController();

  @override
  double? get latNum => double.tryParse(lat.text.trim());

  @override
  double? get lngNum => double.tryParse(lng.text.trim());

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
      namaMataAir,
      namaSistem,
      namaObjek,
      keteranganOperasi,
      nomorPerpres,
      tglLabel,
      lat,
      lng,
      elevasi,
      jiwa,
      debitLdt,
      luasDiAwal,
      luasDiSaatIni,
      suplesiAwal,
      suplesiSaatIni,
      luasDta,
      kapasitasTampungan,
      tahunMulai,
      tahunSelesai,
      tahunRehab,
      statusTanah,
      luasBangunan,
      headPompa,
      debitDimanfaatkan,
      debitSesaat,
      debitKemarau,
      debitHujan,
      panjJaringanAB,
      reservoar,
      hidran,
      panjJaringanIr,
      boxBagi,
      sprinkler,
      namaLembaga,
      legalitas,
      tahunBerdiri,
      kontak,
      litologi,
      instansi,
      kodeBmn,
      ph,
      temperatur,
      tds,
      ...ketKondisi.values,
    ]) {
      c.dispose();
    }
    super.dispose();
  }
}

/// Re-export opsi umum agar step tidak import provider intake langsung.
class MataAirCommon {
  MataAirCommon._();
  static const statusPekerjaan = IntakeOptions.statusPekerjaan;
  static const statusOperasi = IntakeOptions.statusOperasi;
  static const tagging = IntakeOptions.taggingProject;
  static const jenisSistem = IntakeOptions.jenisSistem;
  static const balai = IntakeOptions.namaBalai;
  static const ws = IntakeOptions.namaWs;
  static const das = IntakeOptions.namaDas;
  static const kewenangan = IntakeOptions.kewenangan;
  static const lintas = IntakeOptions.lintasKewenangan;
  static const opOleh = IntakeOptions.diopkanOleh;
  static const serah = IntakeOptions.statusSerahTerima;
}

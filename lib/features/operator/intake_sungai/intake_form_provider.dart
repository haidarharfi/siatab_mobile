import 'package:flutter/material.dart';

import '../../../data/auth_service.dart';
import '../shared/dokumen_mixin.dart';

/// Opsi dropdown statis (dummy) untuk preview UI.
/// Nanti diganti hasil API master (balai/WS/DAS & wilayah admin).
class IntakeOptions {
  IntakeOptions._();

  static const jenisIntake = [
    'Intake Bebas',
    'Tyrolean',
    'Pompa',
    'Broncaptering',
    'Lainnya',
  ];
  static const statusPekerjaan = ['Selesai', 'Dalam Pengerjaan', 'Belum Mulai'];
  static const statusOperasi = [
    'Operasi',
    'Tidak Operasi',
    'Rusak',
    'Rehabilitasi',
  ];
  static const jenisSistem = ['SPAB', 'SPAM', 'Lainnya'];
  static const taggingProject = [
    '-',
    'Pekerjaan Umum',
    'Hibah',
    'APBN',
    'APBD',
  ];
  static const namaBalai = [
    'BBWS BENGAWAN SOLO',
    'BBWS BRANTAS',
    'BBWS CIDANAU CIUJUNG CIDURIAN',
    'BBWS CITARUM',
    'BWS SUMATERA III',
  ];
  static const namaWs = [
    'WS Bengawan Solo',
    'WS Brantas',
    'WS Cidanau-Ciujung',
  ];
  static const namaDas = ['DAS Bengawan Solo', 'DAS Brantas', 'DAS Citarum'];
  static const kewenangan = ['Pusat', 'Provinsi', 'Kabupaten/Kota'];
  static const lintasKewenangan = ['Ya', 'Tidak'];
  static const kondisiFisik = ['Baik', 'Rusak Ringan', 'Rusak Berat'];
  static const statusSerahTerima = ['Sudah', 'Belum'];
  static const sumberDana = ['APBN', 'APBD', 'Hibah', 'Lainnya'];
  static const diopkanOleh = ['PUPR', 'Pemda', 'BUMD', 'Masyarakat', 'Lainnya'];

  static List<String> years({int from = 1980}) {
    final now = DateTime.now().year;
    return [for (var y = now; y >= from; y--) '$y'];
  }
}

/// State terpusat untuk wizard "Tambah Data Air Baku — Intake Sungai".
/// Murni UI state (belum ada submit API).
class IntakeFormProvider extends ChangeNotifier with DokumenMixin {
  IntakeFormProvider({AuthService? auth})
    : _lockedBalai = auth?.isOperator == true ? auth?.balaiNama : null {
    namaBalai = _lockedBalai;
  }

  /// Balai akun operator yang tidak boleh diubah (null untuk admin).
  final String? _lockedBalai;

  bool get balaiLocked => _lockedBalai != null;

  // ---- Step 1: info dasar ----
  final kodeIntegrasi = TextEditingController(text: 'Auto dari sistem');
  final namaSungai = TextEditingController();
  final namaSistem = TextEditingController();
  final namaObjek = TextEditingController();
  final keteranganOperasi = TextEditingController();
  final nomorPerpres = TextEditingController();
  final lat = TextEditingController();
  final lng = TextEditingController();
  final elevasi = TextEditingController();

  String? tahunPengadaan;
  String? jenisIntake;
  String? statusPekerjaan;
  String? statusOperasi;
  String? taggingProject;
  String? jenisSistem;
  DateTime? tglMulaiOperasi;

  String? namaBalai;
  String? namaWs;
  String? namaDas;
  String? kewenangan;
  String? lintasKewenangan;

  String? provinsi;
  String? kota;
  String? kecamatan;
  String? kelurahan;

  // ---- Step 2: manfaat ----
  final jiwa = TextEditingController();
  final debit = TextEditingController();
  String? provLayanan;
  String? kotaLayanan;
  String? kecLayanan;
  String? kelLayanan;

  // ---- Step 3: teknis ----
  final luasDta = TextEditingController();
  final kapasitasTampungan = TextEditingController();
  final tahunMulaiPembangunan = TextEditingController();
  final tahunSelesaiPembangunan = TextEditingController();
  final tahunRehabilitasi = TextEditingController();
  final headPompa = TextEditingController();
  final listrikKva = TextEditingController();
  final solarKva = TextEditingController();
  final gensetKva = TextEditingController();
  final biayaOperasional = TextEditingController();
  final q90 = TextEditingController();
  final debitPengambilan = TextEditingController();
  final idleCapacity = TextEditingController();
  final panjangJaringan = TextEditingController();
  final reservoar = TextEditingController();
  final hidranUmum = TextEditingController();
  final statusTanah = TextEditingController();
  final luasBangunan = TextEditingController();
  final namaLembaga = TextEditingController();
  final legalitas = TextEditingController();
  final tahunBerdiri = TextEditingController();
  final kontakOperator = TextEditingController();
  String? sistemPengambilan;
  String? jenisPompa;
  String? statusSerahTerima;

  // ---- Step 4: kondisi ----
  String? kondisiIntake;
  String? kondisiReservoir;
  String? kondisiPompa;
  String? kondisiPenggerak;
  final ketIntake = TextEditingController();
  final ketReservoir = TextEditingController();
  final ketPompa = TextEditingController();
  final ketPenggerak = TextEditingController();

  /// Kesimpulan otomatis berdasarkan kondisi terburuk.
  String get kesimpulanKondisi {
    final values = [
      kondisiIntake,
      kondisiReservoir,
      kondisiPompa,
      kondisiPenggerak,
    ];
    if (values.every((v) => v == null)) return 'Belum dinilai';
    if (values.any((v) => v == 'Rusak Berat'))
      return 'Rusak Berat — Perlu Penanganan Segera';
    if (values.any((v) => v == 'Rusak Ringan')) return 'Perlu Pemeliharaan';
    if (values.where((v) => v != null).every((v) => v == 'Baik'))
      return 'Berfungsi Baik';
    return 'Sebagian belum dinilai';
  }

  // ---- Step 5: info lain ----
  final instansiPembangun = TextEditingController();
  final kodeBmn = TextEditingController();
  String? sumberPendanaan;
  String? diopkanOleh;

  /// Kategori dokumentasi (alias ke mixin agar kode lama tetap jalan).
  static const dokumenKategori = DokumenMixin.dokumenKategori;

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
    notifyListeners();
  }

  void reset() {
    for (final c in [
      namaSungai,
      namaSistem,
      namaObjek,
      keteranganOperasi,
      nomorPerpres,
      lat,
      lng,
      elevasi,
      jiwa,
      debit,
      luasDta,
      kapasitasTampungan,
      tahunMulaiPembangunan,
      tahunSelesaiPembangunan,
      tahunRehabilitasi,
      headPompa,
      listrikKva,
      solarKva,
      gensetKva,
      biayaOperasional,
      q90,
      debitPengambilan,
      idleCapacity,
      panjangJaringan,
      reservoar,
      hidranUmum,
      statusTanah,
      luasBangunan,
      namaLembaga,
      legalitas,
      tahunBerdiri,
      kontakOperator,
      ketIntake,
      ketReservoir,
      ketPompa,
      ketPenggerak,
      instansiPembangun,
      kodeBmn,
    ]) {
      c.clear();
    }
    tahunPengadaan = null;
    jenisIntake = null;
    statusPekerjaan = null;
    statusOperasi = null;
    taggingProject = null;
    jenisSistem = null;
    tglMulaiOperasi = null;
    namaBalai = _lockedBalai;
    namaWs = null;
    namaDas = null;
    kewenangan = null;
    lintasKewenangan = null;
    provinsi = null;
    kota = null;
    kecamatan = null;
    kelurahan = null;
    provLayanan = null;
    kotaLayanan = null;
    kecLayanan = null;
    kelLayanan = null;
    sistemPengambilan = null;
    jenisPompa = null;
    statusSerahTerima = null;
    kondisiIntake = null;
    kondisiReservoir = null;
    kondisiPompa = null;
    kondisiPenggerak = null;
    sumberPendanaan = null;
    diopkanOleh = null;
    for (final list in dokumen.values) {
      list.clear();
    }
    dokumenLoading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    for (final c in [
      kodeIntegrasi,
      namaSungai,
      namaSistem,
      namaObjek,
      keteranganOperasi,
      nomorPerpres,
      lat,
      lng,
      elevasi,
      jiwa,
      debit,
      luasDta,
      kapasitasTampungan,
      tahunMulaiPembangunan,
      tahunSelesaiPembangunan,
      tahunRehabilitasi,
      headPompa,
      listrikKva,
      solarKva,
      gensetKva,
      biayaOperasional,
      q90,
      debitPengambilan,
      idleCapacity,
      panjangJaringan,
      reservoar,
      hidranUmum,
      statusTanah,
      luasBangunan,
      namaLembaga,
      legalitas,
      tahunBerdiri,
      kontakOperator,
      ketIntake,
      ketReservoir,
      ketPompa,
      ketPenggerak,
      instansiPembangun,
      kodeBmn,
    ]) {
      c.dispose();
    }
    super.dispose();
  }
}

import 'package:flutter/material.dart';

import '../../../data/auth_service.dart';
import '../intake_sungai/intake_form_provider.dart' show IntakeOptions;
import '../shared/dokumen_mixin.dart';

/// Satu item daftar dinamis manfaat (nama + nilai + satuan).
class ManfaatItem {
  ManfaatItem({
    required this.id,
    required this.nama,
    required this.nilai,
    required this.satuan,
  });

  final String id;
  final String nama;
  final String nilai;
  final String satuan;
}

/// Opsi dropdown khusus Embung (acuan spek embung §4).
class EmbungOptions {
  EmbungOptions._();

  static const tipeEmbung = ['Urugan Tanah', 'Urugan Batu', 'Beton', 'Lainnya'];
  static const infoEmbung = ['Embung Baru', 'Embung Eksisting', 'Rehabilitasi'];
  static const sumberAir = ['Sungai', 'Mata Air', 'Air Hujan', 'Lainnya'];
  static const jenisPintu = [
    'Pintu Sorong',
    'Pintu Klep',
    'Pipa',
    'Pelimpah Bebas',
    'Lainnya',
  ];
  static const tipePelimpah = [
    'Pelimpah Samping',
    'Pelimpah Muka',
    'Tanpa Pelimpah',
    'Lainnya',
  ];
  static const statusBangunan = ['Baik', 'Rusak Ringan', 'Rusak Berat'];
}

/// State terpusat wizard "Tambah Data Air Baku — Embung" (4 tab).
/// Murni UI state + draft lokal (belum ada submit API).
class EmbungFormProvider extends ChangeNotifier with DokumenMixin {
  EmbungFormProvider({AuthService? auth})
    : _lockedBalai = auth?.isOperator == true ? auth?.balaiNama : null {
    namaBalai = _lockedBalai;
  }

  final String? _lockedBalai;

  bool get balaiLocked => _lockedBalai != null;

  // ---- Tab 1: info dasar ----
  final kodeIntegrasi = TextEditingController(text: 'Auto dari sistem');
  final namaInfrastruktur = TextEditingController();
  final kodeBmn = TextEditingController();
  final tahunMulai = TextEditingController();
  final tahunSelesai = TextEditingController();
  final tglOperasiLabel = TextEditingController();
  final deskripsiAset = TextEditingController();
  final lat = TextEditingController();
  final lng = TextEditingController();
  final elevasi = TextEditingController();
  final ketLokasi = TextEditingController();

  String? statusBangunan;
  String? statusOperasi;
  String? statusKondisi;
  String? statusPemeliharaan;
  String? diopkanOleh;
  DateTime? tglMulaiOperasi;
  String? taggingProject;

  String? namaBalai;
  String? namaWs;
  String? namaDas;
  String? kewenangan;
  String? lintasKewenangan;

  String? provinsi;
  String? kota;
  String? kecamatan;
  String? kelurahan;

  // ---- Tab 2: teknis ----
  String? tipeEmbung;
  final ketTipe = TextEditingController();
  String? infoEmbung;
  String? sumberAir;
  final tinggi = TextEditingController();
  final panjangTubuh = TextEditingController();
  final kapasitas = TextEditingController();
  final elevDasarHilir = TextEditingController();
  final elevDasarPondasi = TextEditingController();
  final luasGenangan = TextEditingController();
  final elevPuncak = TextEditingController();
  final lebarPuncak = TextEditingController();
  final panjangPuncak = TextEditingController();
  final lerengHulu = TextEditingController();
  final lerengHilir = TextEditingController();
  final jmlAnakSungai = TextEditingController();
  final jmlMataAir = TextEditingController();
  String? jenisPintu;
  final jmlOutlet = TextEditingController();
  final mab = TextEditingController();
  final man = TextEditingController();
  final mam = TextEditingController();
  final volMab = TextEditingController();
  final volMan = TextEditingController();
  final volMam = TextEditingController();
  String? tipePelimpah;
  final elevMercu = TextEditingController();
  final panjangMercu = TextEditingController();

  // ---- Tab 3: manfaat ----
  final irigasiHa = TextEditingController();
  final airBakuLdt = TextEditingController();
  bool manfaatTernak = false;
  bool manfaatPariwisata = false;
  bool manfaatPerikanan = false;
  final fungsiLain = TextEditingController();

  /// 4 daftar dinamis lokal (nama + luas/debit).
  final List<ManfaatItem> irigasiBaku = [];
  final List<ManfaatItem> irigasiPotensial = [];
  final List<ManfaatItem> irigasiFungsional = [];
  final List<ManfaatItem> layananAirBaku = [];

  void tambahManfaat(
    List<ManfaatItem> list,
    String nama,
    String nilai,
    String satuan,
  ) {
    list.add(
      ManfaatItem(
        id: '${DateTime.now().microsecondsSinceEpoch}',
        nama: nama,
        nilai: nilai,
        satuan: satuan,
      ),
    );
    notifyListeners();
  }

  void hapusManfaat(List<ManfaatItem> list, String id) {
    list.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  // ---- Tab 4: konstruksi ----
  final konsultanDesain = TextEditingController();
  final tglDesainLabel = TextEditingController();
  final pelaksanaDesain = TextEditingController();
  final supervisi = TextEditingController();
  final kontraktor = TextEditingController();
  final biaya = TextEditingController();
  final tglPelaksanaanLabel = TextEditingController();
  final tglKonstruksiLabel = TextEditingController();
  final tglPeresmianLabel = TextEditingController();
  final tahunRehab = TextEditingController();

  DateTime? tglDesain;
  DateTime? tglPelaksanaan;
  DateTime? tglKonstruksi;
  DateTime? tglPeresmian;

  // ---- Dokumen: 11 kategori khusus embung (maks 20 MB per item) ----
  static const embungDocKategori = [
    'Foto Profil Aset',
    'Video Pendek Aset',
    'Plang Nama',
    'Prasasti Peresmian',
    'Gambar Penampang',
    'Gambar Detail Inlet',
    'Gambar Bangunan Pengambilan',
    'Gambar Tampak Depan / Samping',
    'Aset Foto',
    'Aset Video',
    'As Built Drawing',
  ];

  @override
  List<String> get docCategories => embungDocKategori;

  @override
  double? get latNum => double.tryParse(lat.text.trim());

  @override
  double? get lngNum => double.tryParse(lng.text.trim());

  /// Kategori bergambar (dapat tombol Kamera/Galeri).
  static bool isFotoKategori(String kategori) {
    final k = kategori.toLowerCase();
    return k.contains('foto') ||
        k.contains('gambar') ||
        k.contains('plang') ||
        k.contains('prasasti');
  }

  static bool isVideoKategori(String kategori) =>
      kategori.toLowerCase().contains('video');

  void setDropdown(void Function() apply) {
    apply();
    notifyListeners();
  }

  void _setTanggalLabel(TextEditingController label, DateTime? value) {
    label.text = value == null
        ? ''
        : '${value.day}/${value.month}/${value.year}';
  }

  void setTglOperasi(DateTime? value) {
    tglMulaiOperasi = value;
    _setTanggalLabel(tglOperasiLabel, value);
    notifyListeners();
  }

  void setTglDesain(DateTime? value) {
    tglDesain = value;
    _setTanggalLabel(tglDesainLabel, value);
    notifyListeners();
  }

  void setTglPelaksanaan(DateTime? value) {
    tglPelaksanaan = value;
    _setTanggalLabel(tglPelaksanaanLabel, value);
    notifyListeners();
  }

  void setTglKonstruksi(DateTime? value) {
    tglKonstruksi = value;
    _setTanggalLabel(tglKonstruksiLabel, value);
    notifyListeners();
  }

  void setTglPeresmian(DateTime? value) {
    tglPeresmian = value;
    _setTanggalLabel(tglPeresmianLabel, value);
    notifyListeners();
  }

  void setManfaatSekunder(void Function() apply) {
    apply();
    notifyListeners();
  }

  @override
  void dispose() {
    for (final c in [
      kodeIntegrasi,
      namaInfrastruktur,
      kodeBmn,
      tahunMulai,
      tahunSelesai,
      tglOperasiLabel,
      deskripsiAset,
      lat,
      lng,
      elevasi,
      ketLokasi,
      ketTipe,
      tinggi,
      panjangTubuh,
      kapasitas,
      elevDasarHilir,
      elevDasarPondasi,
      luasGenangan,
      elevPuncak,
      lebarPuncak,
      panjangPuncak,
      lerengHulu,
      lerengHilir,
      jmlAnakSungai,
      jmlMataAir,
      jmlOutlet,
      mab,
      man,
      mam,
      volMab,
      volMan,
      volMam,
      elevMercu,
      panjangMercu,
      irigasiHa,
      airBakuLdt,
      fungsiLain,
      konsultanDesain,
      tglDesainLabel,
      pelaksanaDesain,
      supervisi,
      kontraktor,
      biaya,
      tglPelaksanaanLabel,
      tglKonstruksiLabel,
      tglPeresmianLabel,
      tahunRehab,
    ]) {
      c.dispose();
    }
    super.dispose();
  }
}

/// Re-export opsi umum agar step embung tidak import provider intake langsung.
class EmbungCommon {
  EmbungCommon._();
  static const statusOperasi = IntakeOptions.statusOperasi;
  static const tagging = IntakeOptions.taggingProject;
  static const balai = IntakeOptions.namaBalai;
  static const ws = IntakeOptions.namaWs;
  static const das = IntakeOptions.namaDas;
  static const kewenangan = IntakeOptions.kewenangan;
  static const lintas = IntakeOptions.lintasKewenangan;
  static const opOleh = IntakeOptions.diopkanOleh;
}

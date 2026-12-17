import 'dart:io';

import 'package:flutter/material.dart';

import '../../../data/auth_service.dart';
import '../../../data/infrastructure_submit_service.dart';
import '../../../data/master_data_repository.dart';
import '../shared/submit_flow.dart';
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

/// Opsi dropdown Embung — disamakan persis dengan form website
/// (storage/formSetting/EmbungForm.json) supaya nilai tersimpan valid.
class EmbungOptions {
  EmbungOptions._();

  static const statusBangunan = [
    'Tahap Rencana',
    'Sudah Terbangun',
    'Sedang Dibangun',
    'Potensi',
  ];
  static const statusOperasi = [
    'Beroperasi',
    'Tidak Beroperasi',
    'Tidak Diketahui',
  ];
  static const statusInfrastruktur = [
    'Baik/Beroperasi',
    'Hilang/Tidak Beroperasi',
    'Rusak Ringan',
    'Rusak Berat',
  ];
  static const statusPemeliharaan = [
    'Sudah',
    'Tidak/Belum',
    'Sudah OP',
    'Belum OP',
  ];
  static const opOleh = ['Pusat', 'Provinsi', 'Kabupaten/Kota', 'Dinas'];
  static const tagging = [
    'Dukungan Kawasan Perpres 79-80',
    'Ibukota Negara (IKN)',
    'Major Project',
    'Proyek Strategis Nasional',
  ];
  static const kewenangan = [
    'Pusat',
    'Provinsi',
    'Kabupaten / Kota',
    'Masyarakat',
  ];
  static const lintasKewenangan = [
    'Dalam Kabupaten / Kota',
    'Strategis Nasional',
    'Lintas Provinsi',
    'Lintas Kabupaten / Kota',
    'Lintas Negara',
  ];
  static const tipeEmbung = ['Urugan', 'Beton', 'Komposit Kombinasi'];
  static const infoEmbung = [
    'Embung Baru/Pemerintah',
    'Embung Pemerintah Rehabilitasi',
    'Embung Rakyat Rehabilitasi',
    'Embung Desa Rehabilitasi',
  ];
  static const sumberAir = ['Sungai', 'Mata Air', 'Tadah Hujan'];
  static const jenisPintu = [
    'Irigasi',
    'Pengendali Banjir',
    'Perikanan',
    'Peternakan',
  ];
  static const tipePelimpah = [
    'Pelimpah Ogee (Overflow/ogee spillway)',
    'Pelimpah Ambang Lebar (Broad Crested Weir)',
    'Pelimpah Ambang Tipis (Sharp Crested Weir)',
    'Pelimpah Saluran Terbuka (Chute/Channel Spillway)',
  ];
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

  /// Label dokumen app → kategori file server (FileCategory::embungFileCategories).
  static const fileKategoriServer = {
    'Foto Profil Aset': 'foto_profil_aset',
    'Video Pendek Aset': 'pendek_aset',
    'Plang Nama': 'plang_nama',
    'Prasasti Peresmian': 'prasasti_peresmian',
    'Gambar Penampang': 'penampang_melintang',
    'Gambar Detail Inlet': 'detail_inlet_outlet',
    'Gambar Bangunan Pengambilan': 'bangunan_pelengkap',
    'Gambar Tampak Depan / Samping': 'tampak_embung_elevasi_muka_air',
    'Aset Foto': 'aset_foto',
    'Aset Video': 'aset_video',
    'As Built Drawing': 'as_build_drawing',
  };

  /// Data untuk `POST /api/embung` (nama field = form website).
  Future<SubmitPayload> toSubmitPayload(MasterDataRepository master) async {
    final balaiId = await master.idOf(MasterKind.balai, namaBalai);
    if (namaBalai != null && balaiId == null) {
      throw PayloadException('Balai "$namaBalai" tidak ditemukan di server.');
    }
    return SubmitPayload(
      fields: buildFields(balaiId: balaiId),
      files: files,
    );
  }

  Map<String, List<File>> get files =>
      filesByServerCategory(dokumen, fileKategoriServer);

  /// Field form (tanpa berkas); dipisah supaya mudah dites.
  Map<String, Object?> buildFields({int? balaiId}) {
    String? t(TextEditingController c) => SubmitFormat.text(c.text);
    String? n(TextEditingController c) => SubmitFormat.number(c.text);
    List<Map<String, Object?>> irigasi(List<ManfaatItem> list) => [
      for (final item in list)
        {'nama_daerah_irigasi': item.nama, 'luas_daerah_irigasi': item.nilai},
    ];
    final lainnya = SubmitFormat.text(fungsiLain.text);
    return {
      'nama_infrastruktur': t(namaInfrastruktur),
      'kode_bmn': t(kodeBmn),
      'status_bangunan': statusBangunan,
      'tahun_pembangunan': t(tahunMulai),
      'tahun_selesai_pembangunan': t(tahunSelesai),
      'status_operasi': statusOperasi,
      'status_infrastruktur': statusKondisi,
      'status_pemeliharaan': statusPemeliharaan,
      'op_oleh': diopkanOleh,
      'tanggal_mulai_beroperasi': SubmitFormat.dmyDash(tglMulaiOperasi),
      'data_tagging': taggingProject == null ? null : [taggingProject],
      'deskripsi_aset': t(deskripsiAset),
      'latitude': n(lat),
      'longitude': n(lng),
      'balai_id': balaiId,
      'wilayah_sungai': namaWs,
      'daerah_aliran_sungai': namaDas,
      'kewenangan': kewenangan,
      'lintas_kewenangan': lintasKewenangan,
      'provinsi': provinsi,
      'kota_kabupaten': kota,
      'kecamatan': kecamatan,
      'kelurahan': kelurahan,
      'keterangan_lokasi': t(ketLokasi),
      'data_teknis': {
        'type': tipeEmbung,
        'keterangan_type': t(ketTipe),
        'jenis': infoEmbung,
        'sumber_air': sumberAir,
        'tinggi_m': n(tinggi),
        'panjang_tubuh_m': n(panjangTubuh),
        'kapasitas_volume_m3': n(kapasitas),
        'elevasi_dasar_sungai_hilir_mdpl': n(elevDasarHilir),
        'elevasi_dasar_pondasi_mdpl': n(elevDasarPondasi),
        'luas_genangan_ha': n(luasGenangan),
        'elevasi_puncak_mdpl': n(elevPuncak),
        'lebar_puncak_m': n(lebarPuncak),
        'panjang_puncak_m': n(panjangPuncak),
        'kemiringan_lereng_hulu': t(lerengHulu),
        'kemiringan_lereng_hilir': t(lerengHilir),
      },
      'data_inlet_outlet': {
        'inlet': {
          'jumlah_anak_sungai': n(jmlAnakSungai),
          'jumlah_mata_air': n(jmlMataAir),
        },
        'outlet': {
          'jenis_pintu': jenisPintu == null ? null : [jenisPintu],
          'jumlah': n(jmlOutlet),
        },
      },
      'data_konservasi': {
        'elevasi_muka_air_banjir_mdpl': n(mab),
        'elevasi_muka_air_normal_mdpl': n(man),
        'elevasi_muka_air_minimal_mdpl': n(mam),
        'volume_tampungan_muka_air_banjir_m3': n(volMab),
        'volume_tampungan_muka_air_normal_m3': n(volMan),
        'volume_tampungan_muka_air_minimal_m3': n(volMam),
      },
      'data_pelimpah': {
        'type': tipePelimpah,
        'elevasi_mercu_mdpl': n(elevMercu),
        'panjang_mercu_m': n(panjangMercu),
      },
      'data_manfaat': {
        'irigasi_ha': n(irigasiHa),
        'sumber_penyediaan_air_baku_liter_detik': n(airBakuLdt),
        'ternak': manfaatTernak,
        'pariwisata': manfaatPariwisata,
        'perikanan': manfaatPerikanan,
        'lainnya': lainnya != null,
        'lainnya_keterangan': lainnya,
        'irigasi_baku': irigasi(irigasiBaku),
        'irigasi_potensial': irigasi(irigasiPotensial),
        'irigasi_fungsional': irigasi(irigasiFungsional),
        'air_baku': [
          for (final item in layananAirBaku)
            {
              'layanan_nama_air_baku': item.nama,
              'layanan_debit_air_baku': item.nilai,
            },
        ],
      },
      'data_konstruksi': {
        'konsultan_desain': t(konsultanDesain),
        'tanggal_desain': SubmitFormat.dmyDash(tglDesain),
        'tanggal_pelaksanaan_desain': t(pelaksanaDesain),
        'konsultan_supervisi': t(supervisi),
        'kontraktor': t(kontraktor),
        'biaya': n(biaya),
        'tanggal_masa_pelaksanaan': SubmitFormat.dmyDash(tglPelaksanaan),
        'tanggal_konstruksi': SubmitFormat.dmyDash(tglKonstruksi),
        'tanggal_peresmian': SubmitFormat.dmyDash(tglPeresmian),
        'tahun_rehab_terakhir': t(tahunRehab),
      },
    };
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

/// Alias lama untuk step embung (sekarang memakai opsi website).
class EmbungCommon {
  EmbungCommon._();
  static const statusOperasi = EmbungOptions.statusOperasi;
  static const tagging = EmbungOptions.tagging;
  static const kewenangan = EmbungOptions.kewenangan;
  static const lintas = EmbungOptions.lintasKewenangan;
  static const opOleh = EmbungOptions.opOleh;
}

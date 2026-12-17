import 'package:flutter/material.dart';

import '../../../data/auth_service.dart';
import '../../../data/infrastructure_submit_service.dart';
import '../../../data/master_data_repository.dart';
import '../../../data/region_repository.dart';
import '../shared/submit_flow.dart';
import '../shared/dokumen_mixin.dart';
import '../shared/web_options.dart';

/// Opsi dropdown statis (dummy) untuk preview UI.
/// Nanti diganti hasil API master (balai/WS/DAS & wilayah admin).
class IntakeOptions {
  IntakeOptions._();

  // Disamakan dengan form website (SungaiForm.json).
  static const jenisIntake = [
    'Bendung Tetap',
    'Bendung Gerak',
    'Bendung Karet',
    'Free Intake',
    'Jembatan',
    'Ponton',
    'Tyroller',
  ];
  static const statusPekerjaan = WebOptions.statusPekerjaanSungai;
  static const statusOperasi = WebOptions.statusOperasi;
  static const jenisSistem = WebOptions.jenisSistem;
  static const sumberAir = ['Bendungan', 'Sungai', 'Embung'];
  static const jenisSpam = ['SPAM', 'SPAM Regional'];
  static const sistemPengambilan = ['Pompa', 'Gravitasi'];
  static const jenisPompa = [
    'Sentrifugal',
    'Submersible',
    'Turbin',
    'Tanpa Pompa / Gravitasi',
  ];
  static const taggingProject = WebOptions.tagging;
  static const kewenangan = WebOptions.kewenanganUmum;
  static const lintasKewenangan = WebOptions.lintasKewenangan;
  static const kondisiFisik = WebOptions.kondisi;
  static const statusSerahTerima = WebOptions.serahTerima;
  static const sumberDana = WebOptions.sumberDana;
  static const diopkanOleh = WebOptions.opOlehUmum;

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
  String? sumberAirIntake;
  String? jenisSpam;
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

  static const fileKategoriServer = {
    'Aset Foto': 'aset_foto',
    'Aset Video': 'aset_video',
    'GeoJSON': 'geojson',
    'Detail Sebelum Rehab': 'detail_sebelum_rehab',
    'Detail Item Rehab': 'detail_item_rehab',
    'Media Lain': 'media_lain',
  };

  /// Data untuk `POST /api/sungai`.
  Future<SubmitPayload> toSubmitPayload(
    MasterDataRepository master,
    RegionRepository regions,
  ) async {
    final ids = await resolveMasterIds(
      master,
      balai: namaBalai,
      ws: namaWs,
      das: namaDas,
    );
    final region = await resolveRegionIds(
      regions,
      provinsi: provinsi,
      kota: kota,
      kecamatan: kecamatan,
      kelurahan: kelurahan,
    );
    final layanan = await resolveRegionIds(
      regions,
      provinsi: provLayanan,
      kota: kotaLayanan,
      kecamatan: kecLayanan,
      kelurahan: kelLayanan,
    );
    return SubmitPayload(
      fields: buildFields(ids: ids, region: region, layanan: layanan),
      files: filesByServerCategory(dokumen, fileKategoriServer),
    );
  }

  Map<String, Object?> buildFields({
    MasterIds ids = const MasterIds(),
    RegionIds region = const RegionIds(),
    RegionIds layanan = const RegionIds(),
  }) {
    String? t(TextEditingController c) => SubmitFormat.text(c.text);
    String? n(TextEditingController c) => SubmitFormat.number(c.text);
    Map<String, Object?> kondisi(String? value, TextEditingController ket) => {
      'kondisi': value,
      'keterangan': t(ket),
    };
    return {
      'nama_sungai': t(namaSungai),
      'nama_sistem': t(namaSistem),
      'nama_objek': t(namaObjek),
      'tahun_pengadaan': tahunPengadaan,
      'jenis_intake': jenisIntake,
      'status_pekerjaan': statusPekerjaan,
      'status_operasi': statusOperasi,
      'keterangan_operasi': t(keteranganOperasi),
      'tagging_project': taggingProject,
      'no_perpres': t(nomorPerpres),
      'tgl_operasi': SubmitFormat.ymdSlash(tglMulaiOperasi),
      'jenis_sistem': jenisSistem,
      'sumber_air': sumberAirIntake,
      'lat': n(lat),
      'lng': n(lng),
      'balai_id': ids.balai,
      'ws_id': ids.ws,
      'das_id': ids.das,
      'kewenangan': kewenangan,
      'lintas_kewenangan': lintasKewenangan,
      'provinsi_id': region.provinsi,
      'kota_id': region.kota,
      'kecamatan_id': region.kecamatan,
      'kelurahan_id': region.kelurahan,
      'manfaat_jiwa': n(jiwa),
      'manfaat_debit': n(debit),
      'dl_prov_id': layanan.provinsi,
      'dl_kota_id': layanan.kota,
      'dl_kec_id': layanan.kecamatan,
      'dl_kel_id': layanan.kelurahan,
      'tahun_mulai_pembangunan': t(tahunMulaiPembangunan),
      'tahun_selesai_pembangunan': t(tahunSelesaiPembangunan),
      'kode_bmn': t(kodeBmn),
      'op_oleh': diopkanOleh,
      'detail': {
        'elevasi': n(elevasi),
        'manfaat': {
          'status_air_baku': jenisSistem == 'Sistem Penyediaan Air Minum (SPAM)'
              ? jenisSpam
              : null,
        },
        'teknis': {
          'luas_dta': n(luasDta),
          'kapasitas_tampungan': n(kapasitasTampungan),
          'sistem_pengambilan_air': sistemPengambilan,
          'tahun_rehabilitasi': t(tahunRehabilitasi),
          'status_serah_terima_kelola': statusSerahTerima,
          'pompa': {'jenis': jenisPompa, 'head': n(headPompa)},
          'sumber_penggerak': {
            'listrik': n(listrikKva),
            'solar_cell': n(solarKva),
            'genset': n(gensetKva),
            'biaya_operasional': n(biayaOperasional),
          },
          'debit': {
            'q_90': n(q90),
            'pengambilan': n(debitPengambilan),
            'iddle_capacity': n(idleCapacity),
          },
          'jaringan_air_baku': {
            'panjang': n(panjangJaringan),
            'reservoar': n(reservoar),
            'hidran_umum': n(hidranUmum),
          },
          'aset': {
            'status_tanah': t(statusTanah),
            'luas_bangunan': n(luasBangunan),
          },
          'kelembagaan': {
            'nama': t(namaLembaga),
            'legalitas': t(legalitas),
            'tahun_berdiri': t(tahunBerdiri),
            'no_kontak': t(kontakOperator),
          },
        },
        'kondisi': {
          'intake_bangunan': kondisi(kondisiIntake, ketIntake),
          'intake_reservoir': kondisi(kondisiReservoir, ketReservoir),
          'pompa': kondisi(kondisiPompa, ketPompa),
          'penggerak': kondisi(kondisiPenggerak, ketPenggerak),
        },
        'info_lain': {
          'instansi_pembangunan': t(instansiPembangun),
          'status_pendanaan': sumberPendanaan,
        },
      },
    };
  }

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
    sumberAirIntake = null;
    jenisSpam = null;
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

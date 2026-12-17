import 'package:flutter/material.dart';

import '../../../data/auth_service.dart';
import '../../../data/infrastructure_submit_service.dart';
import '../../../data/master_data_repository.dart';
import '../../../data/region_repository.dart';
import '../shared/submit_flow.dart';
import '../shared/web_options.dart';
import '../shared/dokumen_mixin.dart';

/// Opsi dropdown khusus Sumur (acuan spek sumur).
class SumurOptions {
  SumurOptions._();

  // Disamakan dengan form website (SumurForm.json).
  static const fungsiSumur = ['Air Baku', 'JIAT'];
  static const jenisSumur = ['Artesis (Self Flowing)', 'Tidak Artesis'];
  static const jenisPipa = ['PVC', 'Blacksteel', 'GIP'];
  static const jenisScreen = ['Pabrikasi', 'Manual'];
  static const statusPemeliharaan = [
    'Baik',
    'Preventif',
    'Korektif',
    'Rehabilitatif',
    'Belum Diketahui',
  ];
  static const indexPertanaman = ['-', 'IP 100', 'IP 200', 'IP 300'];
  static const jenisPompa = [
    'Sentrifugal',
    'Submersible',
    'Turbin',
    'Mesin Diesel',
    'Tidak Ada',
  ];
  static const sumberDaya = [
    'PLN',
    'Pompa(diesel/bensin)',
    'Solar Panel',
    'Hybrid',
    'Tidak Ada',
  ];
  static const jenisMonitoring = [
    'AWLR',
    'Flow meter',
    'Kualitas Air',
    'Tidak Ada',
  ];
  static const bakuMutu = ['Kelas 1', 'Kelas 2', 'Kelas 3', 'Kelas 4'];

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

  static const kondisiServer = {
    'Sumur': 'sumur',
    'Reservoir': 'reservoir',
    'Pompa': 'pompa',
    'Rumah Pompa': 'rumah_pompa',
    'Hidran Umum': 'air_baku.hidran_umum',
    'Pipa / Saluran Air Baku': 'air_baku.pipa_saluran',
    'Pipa / Saluran JIAT': 'air_tanah.pipa_saluran',
    'Box Pembagi': 'air_tanah.box_pembagi',
    'Sprinkler': 'air_tanah.sprinkler',
    'Tenaga Penggerak': 'penggerak',
  };

  static const kondisiTidakAda = {
    'Reservoir',
    'Hidran Umum',
    'Pipa / Saluran Air Baku',
    'Pipa / Saluran JIAT',
    'Box Pembagi',
    'Sprinkler',
  };

  /// Label dokumen app → kategori file server (sumurFileCategories).
  static const fileKategoriServer = {
    'Aset Foto': 'aset_foto',
    'Aset Video': 'aset_video',
    'Logbor': 'logbor',
    'Skema Bangunan': 'skema_bangunan',
    'Skema Irigasi': 'skema_irigasi',
    'Geojson': 'geojson',
    'Media Lain': 'media_lain',
    'Detail Sebelum Rehab': 'detail_sebelum_rehab',
    'Detail Item Rehab': 'detail_item_rehab',
    'Data Teknis Sumur': 'data_teknis_sumur',
  };

  /// Data untuk `POST /api/sumur`.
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
    return SubmitPayload(
      fields: buildFields(ids: ids, region: region),
      files: filesByServerCategory(dokumen, fileKategoriServer),
    );
  }

  Map<String, Object?> buildFields({
    MasterIds ids = const MasterIds(),
    RegionIds region = const RegionIds(),
  }) {
    String? t(TextEditingController c) => SubmitFormat.text(c.text);
    String? n(TextEditingController c) => SubmitFormat.number(c.text);
    return {
      'kode_integrasi_monev': t(kodeMonev),
      'kode_sumur': t(kodeSumur),
      'nama_sumur_new': t(namaSumur),
      'fungsi_sumur': fungsiSumur,
      'status_pekerjaan': statusPekerjaan,
      'status_operasi': statusOperasi,
      'keterangan_operasi': t(keteranganOperasi),
      'tagging_project': taggingProject,
      'no_perpres': t(nomorPerpres),
      'tgl_operasi': SubmitFormat.ymdSlash(tglMulaiOperasi),
      'lat': n(lat),
      'lng': n(lng),
      'balai_id': ids.balai,
      'ws_id': ids.ws,
      'nama_cat': namaCat,
      'das_id': ids.das,
      'kewenangan': kewenangan,
      'provinsi_id': region.provinsi,
      'kota_id': region.kota,
      'kecamatan_id': region.kecamatan,
      'kelurahan_id': region.kelurahan,
      'debit_awal': n(debitOptimum),
      'debit_andalan': n(debitPompa),
      'debit_konservasi': n(debitReserve),
      'manfaat_jiwa': n(jiwa),
      'manfaat_luas_di_awal': n(luasDiAwal),
      'manfaat_luas_di_saat_ini': n(luasDiSaatIni),
      'tahun_mulai_pembangunan': t(tahunMulai),
      'tahun_selesai_pembangunan': t(tahunSelesai),
      'status_pemeliharaan': statusPemeliharaan,
      'index_pertanaman': indexPertanaman,
      'luas_baku': n(luasBaku1),
      'luas_potensi': n(luasBaku2),
      'luas_fungsi': n(luasBaku3),
      'sumber_daya_pompa': sumberDaya,
      'jenis_monitoring': jenisMonitoring == null ? null : [jenisMonitoring],
      'salinitas': n(salinitas),
      'kode_bmn': t(kodeBmn),
      'op_oleh': diopkanOleh,
      'detail': {
        'elevasi': n(elevasi),
        'manfaat': {
          'irigasi': {'nama_di': t(namaDI)},
        },
        'teknis': {
          'jenis_sumur': jenisSumur,
          'kedalaman_sumur': n(kedalamanSumur),
          'jenis_pipa': jenisPipa,
          'tahun_rehabilitasi': t(tahunPemeliharaan),
          'status_serah_terima_kelola': serahTerima,
          'pompa': {
            'jenis': jenisPompa,
            'head': n(headPompa),
            'kedalaman': n(kedalamanPompa),
          },
          'sumber_penggerak': {'biaya_operasional': n(biayaBulanan)},
          'aset': {
            'status_tanah': t(statusTanah),
            'luas_bangunan': n(luasBangunan),
          },
          'jaringan_air_baku': {
            'panjang': n(panjJaringanAB),
            'reservoar': n(reservoar),
            'hidran_umum': n(hidran),
          },
          'jaringan_irigasi': {
            'panjang': n(panjJaringanJIAT),
            'jml_box_bagi': n(boxBagi),
            'jml_sprinkler': n(sprinkler),
          },
          'kelembagaan': {'nama': t(namaLembaga)},
        },
        'kondisi': kondisiPayload(kondisiServer, kondisi, ketKondisi),
        'info_lain': {
          'screen': {
            'posisi': n(kedalamanScreen),
            'panjang': n(panjangScreen),
            'jenis': jenisScreen,
          },
          'parameter_kualitas_air': {
            'baku_mutu': bakuMutu,
            'ph': n(ph),
            'temperatur': n(temperatur),
            'tds': n(tds),
          },
          'parameter_hidraulik': {
            'konduktivitas': n(konduktivitas),
            'storativitas': n(storativitas),
            'transmisivitas': n(transmisivitas),
          },
          'parameter_muka_air': {'swl': n(swl), 'dwl': n(dwl)},
          'instansi_pembangunan': t(instansi),
          'status_pendanaan': sumberDana,
        },
      },
    };
  }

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
  static const statusPekerjaan = WebOptions.statusPekerjaanSumur;
  static const statusOperasi = WebOptions.statusOperasi;
  static const tagging = WebOptions.tagging;
  static const kewenangan = WebOptions.kewenanganSumur;
  static const lintas = WebOptions.lintasKewenangan;
  static const opOleh = WebOptions.opOlehSumur;
  static const serah = WebOptions.serahTerima;
  static const dana = WebOptions.sumberDana;
}

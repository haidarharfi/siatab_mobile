import 'package:flutter/material.dart';

import '../../../data/auth_service.dart';
import '../../../data/infrastructure_submit_service.dart';
import '../../../data/master_data_repository.dart';
import '../../../data/region_repository.dart';
import '../shared/submit_flow.dart';
import '../shared/web_options.dart';
import '../shared/dokumen_mixin.dart';

/// Opsi dropdown khusus PAH/ABSAH (acuan pahabsah.md).
class PahOptions {
  PahOptions._();

  static const kelompokData = WebOptions.kelompokDataPah;
  static const sistemPengambilan = WebOptions.sistemPengambilanPah;
  static const kondisiItems = [
    'Reservoir',
    'Rumah Pompa',
    'Pompa',
    'Saringan',
    'Hidran Umum',
    'Pipa / Saluran',
    'Tenaga Penggerak',
  ];
}

/// State terpusat wizard "Tambah Data Air Baku — PAH/ABSAH" (5 tab).
/// Murni UI state + draft lokal (belum ada submit API).
class PahFormProvider extends ChangeNotifier with DokumenMixin {
  PahFormProvider({AuthService? auth})
    : _lockedBalai = auth?.isOperator == true ? auth?.balaiNama : null {
    namaBalai = _lockedBalai;
  }

  final String? _lockedBalai;

  bool get balaiLocked => _lockedBalai != null;

  // ---- Tab 1: info dasar ----
  final kodeIntegrasi = TextEditingController(text: 'Auto dari sistem');
  final sumberAir = TextEditingController();
  final namaObjek = TextEditingController();
  final keteranganOperasi = TextEditingController();
  final nomorPerpres = TextEditingController();
  final tglLabel = TextEditingController();
  final lat = TextEditingController();
  final lng = TextEditingController();
  final elevasi = TextEditingController();

  String? kelompokData;
  String? statusPekerjaan;
  String? statusOperasi;
  String? taggingProject;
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

  // ---- Tab 2: curah hujan ----
  String? sistemPengambilan;
  final curahHujan = TextEditingController();
  final durasiHujan = TextEditingController();
  final luasAtap = TextEditingController();

  // ---- Tab 3: teknis ----
  final tahunMulai = TextEditingController();
  final tahunSelesai = TextEditingController();
  final tahunRehab = TextEditingController();
  final statusTanah = TextEditingController();
  final luasBangunan = TextEditingController();
  final jumlahBangunan = TextEditingController();
  final namaLembaga = TextEditingController();
  final legalitas = TextEditingController();
  final tahunBerdiri = TextEditingController();
  final kontak = TextEditingController();

  // ---- Tab 4: kondisi (7 item, tiap item: kondisi + keterangan) ----
  final Map<String, String?> kondisi = {
    for (final item in PahOptions.kondisiItems) item: null,
  };
  final Map<String, TextEditingController> ketKondisi = {
    for (final item in PahOptions.kondisiItems) item: TextEditingController(),
  };

  /// Kesimpulan otomatis berdasarkan kondisi terburuk.
  String get kesimpulanKondisi {
    final rated = kondisi.values.where((v) => v != null).toList();
    if (rated.isEmpty) return 'Belum dinilai';
    if (rated.any((v) => v == 'Rusak Berat'))
      return 'Rusak Berat — Perlu Penanganan Segera';
    if (rated.any((v) => v == 'Rusak Ringan')) return 'Perlu Pemeliharaan';
    if (rated.length == PahOptions.kondisiItems.length &&
        rated.every((v) => v == 'Baik')) {
      return 'Berfungsi Baik';
    }
    return 'Sebagian belum dinilai';
  }

  // ---- Tab 5: info lain ----
  final instansi = TextEditingController();
  final kodeBmn = TextEditingController();
  String? sumberDana;
  String? diopkanOleh;
  String? serahTerima;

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

  /// Komponen kondisi (label app) → key `detail.kondisi.*` di server.
  static const kondisiServer = {
    'Reservoir': 'reservoar',
    'Rumah Pompa': 'rumah_pompa',
    'Pompa': 'pompa',
    'Saringan': 'saringan',
    'Hidran Umum': 'hidran_umum',
    'Pipa / Saluran': 'pipa_saluran',
    'Tenaga Penggerak': 'tenaga_penggerak',
  };

  /// Komponen yang di website boleh bernilai "Tidak Ada".
  static const kondisiTidakAda = {
    'Rumah Pompa',
    'Pompa',
    'Saringan',
    'Hidran Umum',
    'Pipa / Saluran',
    'Tenaga Penggerak',
  };

  static const fileKategoriServer = {
    'Aset Foto': 'aset_foto',
    'Aset Video': 'aset_video',
    'GeoJSON': 'geojson',
    'Detail Sebelum Rehab': 'detail_sebelum_rehab',
    'Detail Item Rehab': 'detail_item_rehab',
    'Media Lain': 'media_lain',
  };

  /// Data untuk `POST /api/penampunganAirHujan`.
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
      'kelompok_data_dasar': kelompokData,
      'nama_sumber_air': t(sumberAir),
      'nama_objek': t(namaObjek),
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
      'lintas_kewenangan': lintasKewenangan,
      'provinsi_id': region.provinsi,
      'kota_id': region.kota,
      'kecamatan_id': region.kecamatan,
      'kelurahan_id': region.kelurahan,
      'tahun_mulai_pembangunan': t(tahunMulai),
      'tahun_selesai_pembangunan': t(tahunSelesai),
      'kode_bmn': t(kodeBmn),
      'op_oleh': diopkanOleh,
      'detail': {
        'elevasi': n(elevasi),
        'curah_hujan': {
          'sistem_pengambilan_air': sistemPengambilan,
          'rata_rata_tahunan': n(curahHujan),
          'durasi_terlama_dalam_setahun': n(durasiHujan),
          'luas_atas_penangkap_hujan': n(luasAtap),
        },
        'teknis': {
          'tahun_rehabilitasi': t(tahunRehab),
          'status_serah_terima_kelola': serahTerima,
          'aset': {
            'status_tanah': t(statusTanah),
            'luas_bangunan': n(luasBangunan),
            'jml_bangunan': n(jumlahBangunan),
          },
          'kelembagaan': {
            'nama': t(namaLembaga),
            'legalitas': t(legalitas),
            'tahun_berdiri': t(tahunBerdiri),
            'no_kontak': t(kontak),
          },
        },
        'kondisi': kondisiPayload(kondisiServer, kondisi, ketKondisi),
        'info_lain': {
          'instansi_pembangunan': t(instansi),
          'status_pendanaan': sumberDana,
        },
      },
    };
  }

  @override
  void dispose() {
    for (final c in [
      kodeIntegrasi,
      sumberAir,
      namaObjek,
      keteranganOperasi,
      nomorPerpres,
      tglLabel,
      lat,
      lng,
      elevasi,
      curahHujan,
      durasiHujan,
      luasAtap,
      tahunMulai,
      tahunSelesai,
      tahunRehab,
      statusTanah,
      luasBangunan,
      jumlahBangunan,
      namaLembaga,
      legalitas,
      tahunBerdiri,
      kontak,
      instansi,
      kodeBmn,
      ...ketKondisi.values,
    ]) {
      c.dispose();
    }
    super.dispose();
  }
}

/// Re-export opsi umum agar step PAH tidak import provider intake langsung.
/// (IntakeOptions.statusPekerjaan/statusOperasi/tagging/balai/ws/das/
/// kewenangan/sumberDana/diopkanOleh/serahTerima dipakai ulang.)
class PahCommon {
  PahCommon._();
  static const statusPekerjaan = WebOptions.statusPekerjaanSungai;
  static const statusOperasi = WebOptions.statusOperasi;
  static const tagging = WebOptions.tagging;
  static const kewenangan = WebOptions.kewenanganUmum;
  static const lintas = WebOptions.lintasKewenangan;
  static const dana = WebOptions.sumberDana;
  static const opOleh = WebOptions.opOlehUmum;
  static const serah = WebOptions.serahTerima;
}

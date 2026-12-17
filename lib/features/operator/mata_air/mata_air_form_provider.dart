import 'package:flutter/material.dart';

import '../../../data/auth_service.dart';
import '../../../data/infrastructure_submit_service.dart';
import '../../../data/master_data_repository.dart';
import '../../../data/region_repository.dart';
import '../shared/submit_flow.dart';
import '../shared/web_options.dart';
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

  static const bakuMutu = ['Kelas 1', 'Kelas 2', 'Kelas 3', 'Kelas 4'];

  static const sumberDana = WebOptions.sumberDana;
  static const sistemPengambilan = ['Pompa', 'Gravitasi'];
  static const jenisPompa = ['Sentrifugal', 'Submersible', 'Turbin'];
  static const jenisSpam = ['SPAM', 'SPAM Regional'];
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
  String? jenisSpam;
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

  static const kondisiServer = {
    'Broncaptering': 'broncaptering',
    'Reservoir': 'reservoir',
    'Pompa': 'pompa',
    'Rumah Pompa': 'rumah_pompa',
    'Hidran Umum': 'hidran_umum',
    'Pipa / Saluran Air Baku': 'pipa_saluran_air_baku',
    'Pipa / Saluran Air Tanah': 'pipa_saluran_air_tanah',
    'Box Pembagi': 'box_pembagi',
    'Sprinkler': 'sprinkler',
    'Penggerak': 'penggerak',
  };

  static const kondisiTidakAda = {
    'Reservoir',
    'Pompa',
    'Rumah Pompa',
    'Hidran Umum',
    'Box Pembagi',
    'Sprinkler',
    'Penggerak',
  };

  static const fileKategoriServer = {
    'Aset Foto': 'aset_foto',
    'Aset Video': 'aset_video',
    'GeoJSON': 'geojson',
    'Detail Sebelum Rehab': 'detail_sebelum_rehab',
    'Detail Item Rehab': 'detail_item_rehab',
    'Media Lain': 'media_lain',
  };

  bool get isSpam => jenisSistem == 'Sistem Penyediaan Air Minum (SPAM)';

  /// Data untuk `POST /api/mataAir`.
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
      provinsi: layProv,
      kota: layKota,
      kecamatan: layKec,
      kelurahan: layKel,
    );
    final irigasi = await resolveRegionIds(
      regions,
      provinsi: irProv,
      kota: irKota,
      kecamatan: irKec,
      kelurahan: irKel,
    );
    return SubmitPayload(
      fields: buildFields(
        ids: ids,
        region: region,
        layanan: layanan,
        irigasi: irigasi,
      ),
      files: filesByServerCategory(dokumen, fileKategoriServer),
    );
  }

  Map<String, Object?> buildFields({
    MasterIds ids = const MasterIds(),
    RegionIds region = const RegionIds(),
    RegionIds layanan = const RegionIds(),
    RegionIds irigasi = const RegionIds(),
  }) {
    String? t(TextEditingController c) => SubmitFormat.text(c.text);
    String? n(TextEditingController c) => SubmitFormat.number(c.text);
    return {
      'kelompok_data_dasar': 'Mata Air',
      'nama_sungai': t(namaMataAir),
      'nama_sistem': t(namaSistem),
      'nama_objek': t(namaObjek),
      'status_pekerjaan': statusPekerjaan,
      'status_operasi': statusOperasi,
      'keterangan_operasi': t(keteranganOperasi),
      'tagging_project': taggingProject,
      'no_perpres': t(nomorPerpres),
      'tgl_operasi': SubmitFormat.ymdSlash(tglMulaiOperasi),
      'jenis_sistem': jenisSistem,
      'jenis_spam': isSpam ? jenisSpam : null,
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
      'manfaat_jiwa': n(jiwa),
      'manfaat_debit': n(debitLdt),
      'dl_bk_prov_id': layanan.provinsi,
      'dl_bk_kota_id': layanan.kota,
      'dl_bk_kec_id': layanan.kecamatan,
      'dl_bk_kel_id': layanan.kelurahan,
      'dl_jiat_prov_id': irigasi.provinsi,
      'dl_jiat_kota_id': irigasi.kota,
      'dl_jiat_kec_id': irigasi.kecamatan,
      'dl_jiat_kel_id': irigasi.kelurahan,
      'teknis_sistem_pengambilan_air': sistemPengambilan,
      'tahun_mulai_pembangunan': t(tahunMulai),
      'tahun_selesai_pembangunan': t(tahunSelesai),
      'kode_bmn': t(kodeBmn),
      'op_oleh': diopkanOleh,
      'detail': {
        'elevasi': n(elevasi),
        'manfaat': {
          'irigasi': {
            'luas_di': {'awal': n(luasDiAwal), 'saat_ini': n(luasDiSaatIni)},
            'suplesi': {'awal': n(suplesiAwal), 'saat_ini': n(suplesiSaatIni)},
          },
        },
        'teknis': {
          'luas_dta': n(luasDta),
          'kapasitas_tampungan': n(kapasitasTampungan),
          'tahun_rehabilitasi': t(tahunRehab),
          'status_serah_terima_kelola': serahTerima,
          'aset': {
            'status_tanah': t(statusTanah),
            'luas_bangunan': n(luasBangunan),
          },
          'pompa': {'jenis': jenisPompa, 'head': n(headPompa)},
          'debit': {
            'yang_dimanfaatkan': n(debitDimanfaatkan),
            'pengukuran_sesaat': n(debitSesaat),
            'musim_kemarau': n(debitKemarau),
            'musim_hujan': n(debitHujan),
          },
          'jaringan_air_baku': {
            'panjang': n(panjJaringanAB),
            'reservoar': n(reservoar),
            'hidran_umum': n(hidran),
          },
          'jaringan_irigasi': {
            'panjang': n(panjJaringanIr),
            'sistem_jaringan': sistemJaringan,
            'jml_box_bagi': n(boxBagi),
            'jml_sprinkler': n(sprinkler),
            'musim_tanam_mt1': mt1,
            'musim_tanam_mt2': mt2,
            'musim_tanam_mt3': mt3,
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
          'litologi': t(litologi),
          'instansi_pembangunan': t(instansi),
          'status_pendanaan': sumberDana,
          'parameter_kualitas_air': {
            'baku_mutu': bakuMutu,
            'ph': n(ph),
            'temperatur': n(temperatur),
            'tds': n(tds),
          },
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
  static const statusPekerjaan = WebOptions.statusPekerjaanMataAir;
  static const statusOperasi = WebOptions.statusOperasi;
  static const tagging = WebOptions.tagging;
  static const jenisSistem = WebOptions.jenisSistem;
  static const kewenangan = WebOptions.kewenanganUmum;
  static const lintas = WebOptions.lintasKewenangan;
  static const opOleh = WebOptions.opOlehUmum;
  static const serah = WebOptions.serahTerima;
}

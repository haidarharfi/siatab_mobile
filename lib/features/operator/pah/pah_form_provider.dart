import 'package:flutter/material.dart';

import '../../../data/auth_service.dart';
import '../intake_sungai/intake_form_provider.dart' show IntakeOptions;
import '../shared/dokumen_mixin.dart';

/// Opsi dropdown khusus PAH/ABSAH (acuan pahabsah.md).
class PahOptions {
  PahOptions._();

  static const kelompokData = ['ABSAH', 'PAH Komunal', 'PAH Individu'];
  static const sistemPengambilan = [
    'Pompa Dragon',
    'Manual Timba',
    'Perpipaan',
  ];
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
  static const statusPekerjaan = IntakeOptions.statusPekerjaan;
  static const statusOperasi = IntakeOptions.statusOperasi;
  static const tagging = IntakeOptions.taggingProject;
  static const balai = IntakeOptions.namaBalai;
  static const ws = IntakeOptions.namaWs;
  static const das = IntakeOptions.namaDas;
  static const kewenangan = IntakeOptions.kewenangan;
  static const lintas = IntakeOptions.lintasKewenangan;
  static const dana = IntakeOptions.sumberDana;
  static const opOleh = IntakeOptions.diopkanOleh;
  static const serah = IntakeOptions.statusSerahTerima;
}

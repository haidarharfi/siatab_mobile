import 'dart:convert';

import 'package:flutter/material.dart';

enum AssetCategory { sumur, mataAir, intakeSungai, pahAbsah, embung }

/// Status verifikasi yang dinormalisasi untuk badge list operator.
enum VerifyKind { verified, reverify, unverified }

extension VerifyKindInfo on VerifyKind {
  String get label => switch (this) {
    VerifyKind.verified => 'Terverifikasi',
    VerifyKind.reverify => 'Verifikasi Ulang',
    VerifyKind.unverified => 'Belum Terverifikasi',
  };
}

extension AssetCategoryInfo on AssetCategory {
  String get label => switch (this) {
    AssetCategory.sumur => 'Sumur',
    AssetCategory.mataAir => 'Mata Air',
    AssetCategory.intakeSungai => 'Intake Sungai',
    AssetCategory.pahAbsah => 'PAH-ABSAH',
    AssetCategory.embung => 'Embung',
  };

  String get apiPath => switch (this) {
    AssetCategory.sumur => '/api/v2/private/sumur/',
    AssetCategory.mataAir => '/api/v2/private/mataAir/',
    AssetCategory.intakeSungai => '/api/v2/private/sungai/',
    AssetCategory.pahAbsah => '/api/v2/private/penampunganAirHujan/',
    AssetCategory.embung => '/api/data/embung',
  };

  String get publicApiPath => switch (this) {
    AssetCategory.sumur => '/api/public/sumur/',
    AssetCategory.mataAir => '/api/public/mataAir',
    AssetCategory.intakeSungai => '/api/public/sungai',
    AssetCategory.pahAbsah => '/api/public/penampunganAirHujan',
    AssetCategory.embung => '/api/public/embung',
  };

  Color get color => switch (this) {
    AssetCategory.sumur => const Color(0xFF10B981),
    AssetCategory.mataAir => const Color(0xFF0EA5E9),
    AssetCategory.intakeSungai => const Color(0xFF14B8A6),
    AssetCategory.pahAbsah => const Color(0xFF8B5CF6),
    AssetCategory.embung => const Color(0xFF0F3D7A),
  };

  Color get softColor => switch (this) {
    AssetCategory.sumur => const Color(0xFFECFDF5),
    AssetCategory.mataAir => const Color(0xFFE0F2FE),
    AssetCategory.intakeSungai => const Color(0xFFCCFBF1),
    AssetCategory.pahAbsah => const Color(0xFFEDE9FE),
    AssetCategory.embung => const Color(0xFFE8EFF9),
  };

  IconData get icon => switch (this) {
    AssetCategory.sumur => Icons.water_drop,
    AssetCategory.mataAir => Icons.waves_rounded,
    AssetCategory.intakeSungai => Icons.water,
    AssetCategory.pahAbsah => Icons.cloud_outlined,
    AssetCategory.embung => Icons.water_damage_outlined,
  };

  bool get supportsPagination => this != AssetCategory.pahAbsah;

  /// Semua kategori punya endpoint publik (tamu) — termasuk embung lewat
  /// `/api/public/embung`.
  bool get supportsPublic => true;

  /// Semua kategori diambil dari server.
  bool get supportsRemote => true;
}

class WaterAsset {
  const WaterAsset({
    required this.id,
    required this.category,
    required this.name,
    required this.lat,
    required this.lng,
    required this.statusOperasi,
    this.debit,
    this.debitPompa,
    this.luasLayananAwal,
    this.luasLayananSaatIni,
    this.manfaatJiwa,
    this.provinsi,
    this.kota,
    this.kecamatan,
    this.kelurahan,
    this.balai,
    this.fotoUrl,
    this.namaSistem,
    this.kodeSumur,
    this.fungsiSumur,
    this.namaCat,
    this.verifyStatus,
    this.verifyNoteCount = 0,
    this.kodeIntegrasi,
    this.dataFilled,
    this.volumeM3,
  });

  final String id;
  final AssetCategory category;
  final String name;
  final double lat;
  final double lng;
  final String? statusOperasi;
  final double? debit;
  final double? debitPompa;
  final double? luasLayananAwal;
  final double? luasLayananSaatIni;
  final num? manfaatJiwa;
  final String? provinsi;
  final String? kota;
  final String? kecamatan;
  final String? kelurahan;
  final String? balai;
  final String? fotoUrl;

  /// Volume infrastruktur desain (m³) — khusus embung.
  final double? volumeM3;

  /// Nama sistem air baku (misal SPAB/SPAM), bila tersedia di API.
  final String? namaSistem;

  /// Kode sumur (khusus kategori sumur), bila tersedia di API.
  final String? kodeSumur;

  /// Fungsi sumur (Air Baku / Irigasi JIAT / Campuran), bila tersedia.
  final String? fungsiSumur;

  /// Nama CAT (Cekungan Air Tanah), bila tersedia di API.
  final String? namaCat;

  /// Status verifikasi dari API (misal: Terverifikasi / verifikasi ulang).
  final String? verifyStatus;

  /// Jumlah catatan verifikasi (panjang array JSON `verify_note`).
  final int verifyNoteCount;

  /// Kode integrasi / kodefikasi infrastruktur.
  final String? kodeIntegrasi;

  /// Persentase kelengkapan data (0-100).
  final double? dataFilled;

  /// Salinan dengan status/percakapan verifikasi baru (setelah verifikasi).
  WaterAsset withVerification({
    required String? verifyStatus,
    required int verifyNoteCount,
  }) => WaterAsset(
    id: id,
    category: category,
    name: name,
    lat: lat,
    lng: lng,
    statusOperasi: statusOperasi,
    debit: debit,
    debitPompa: debitPompa,
    luasLayananAwal: luasLayananAwal,
    luasLayananSaatIni: luasLayananSaatIni,
    manfaatJiwa: manfaatJiwa,
    provinsi: provinsi,
    kota: kota,
    kecamatan: kecamatan,
    kelurahan: kelurahan,
    balai: balai,
    fotoUrl: fotoUrl,
    namaSistem: namaSistem,
    kodeSumur: kodeSumur,
    fungsiSumur: fungsiSumur,
    namaCat: namaCat,
    verifyStatus: verifyStatus,
    verifyNoteCount: verifyNoteCount,
    kodeIntegrasi: kodeIntegrasi,
    dataFilled: dataFilled,
    volumeM3: volumeM3,
  );

  String get alamat {
    final parts = [
      kelurahan,
      kecamatan,
      kota,
      provinsi,
    ].where((p) => p != null && p.isNotEmpty);
    return parts.isEmpty ? '-' : parts.join(', ');
  }

  bool get hasValidCoordinates =>
      lat.isFinite &&
      lng.isFinite &&
      lat >= -90 &&
      lat <= 90 &&
      lng >= -180 &&
      lng <= 180 &&
      !(lat == 0 && lng == 0);

  /// Pemetaan 3 badge standar: Terverifikasi / Verifikasi Ulang / Belum.
  VerifyKind get verifyKind => verifyKindOf(verifyStatus);

  static VerifyKind verifyKindOf(String? status) {
    final s = (status ?? '').trim().toLowerCase();
    // "belum terverifikasi" juga mengandung kata "terverifikasi".
    if (s.isEmpty || s.contains('belum')) return VerifyKind.unverified;
    if (s.contains('ulang') || s.contains('revisi') || s.contains('perbaiki')) {
      return VerifyKind.reverify;
    }
    if (s.contains('terverifikasi') || s == 'verified' || s == 'valid') {
      return VerifyKind.verified;
    }
    return VerifyKind.unverified;
  }

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static String _idFor(AssetCategory category, dynamic rawId) =>
      '${category.name}-$rawId';

  /// Menghitung jumlah catatan dari string JSON `verify_note` API.
  static int _noteCount(dynamic value) {
    if (value == null) return 0;
    if (value is List) return value.length;
    if (value is String) {
      if (value.trim().isEmpty) return 0;
      try {
        final decoded = jsonDecode(value);
        if (decoded is List) return decoded.length;
      } catch (_) {
        return 0;
      }
    }
    return 0;
  }

  static String? _kodeIntegrasi(Map<String, dynamic> json) =>
      (json['kode_integrasi'] ?? json['kodefikasi']) as String?;

  static String? _pickString(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      final value = json[key];
      if (value is String && value.trim().isNotEmpty) return value;
    }
    return null;
  }

  static String? _pickName(
    Map<String, dynamic> json,
    List<String> mapKeys,
    List<String> stringKeys,
  ) {
    for (final key in mapKeys) {
      final node = json[key];
      if (node is Map<String, dynamic>) {
        final name = node['nama'];
        if (name is String && name.trim().isNotEmpty) return name;
      }
    }
    return _pickString(json, stringKeys);
  }

  factory WaterAsset.fromSumur(Map<String, dynamic> json) {
    return WaterAsset(
      id: _idFor(AssetCategory.sumur, json['id']),
      category: AssetCategory.sumur,
      name: (json['nama_sumur'] as String?)?.trim().isNotEmpty == true
          ? json['nama_sumur'] as String
          : 'Sumur #${json['id']}',
      lat: _toDouble(json['lat']) ?? 0,
      lng: _toDouble(json['lng']) ?? 0,
      statusOperasi: json['status_operasi'] as String?,
      debit:
          _toDouble(json['debit_andalan']) ??
          _toDouble(json['debit_pompa']) ??
          _toDouble(json['debit_awal']),
      debitPompa:
          _toDouble(json['debit_pompa']) ?? _toDouble(json['debit_andalan']),
      luasLayananAwal:
          _toDouble(json['manfaat_luas_di_awal']) ??
          _toDouble(json['luas_layanan_awal']),
      luasLayananSaatIni:
          _toDouble(json['manfaat_luas_di_saat_ini']) ??
          _toDouble(json['luas_layanan_saat_ini']),
      manfaatJiwa: json['manfaat_jiwa'] is num
          ? json['manfaat_jiwa'] as num
          : num.tryParse('${json['manfaat_jiwa']}'),
      provinsi: _pickName(
        json,
        const ['provinsi'],
        const ['wrdc_provinsi', 'nm_provinsi'],
      ),
      kota: _pickName(
        json,
        const ['kota'],
        const ['wrdc_kabupaten', 'nm_kota'],
      ),
      kecamatan: _pickName(
        json,
        const ['kecamatan'],
        const ['wrdc_kecamatan', 'nm_kecamatan'],
      ),
      kelurahan: _pickName(
        json,
        const ['kelurahan'],
        const ['wrdc_desa', 'nm_kelurahan'],
      ),
      balai: _pickName(json, const ['balai'], const ['nm_balai']),
      fotoUrl: json['aset_foto'] as String?,
      kodeSumur: json['kode_sumur'] as String?,
      fungsiSumur: json['fungsi_sumur'] as String?,
      namaCat: json['nama_cat'] as String?,
      verifyStatus: json['verify_status'] as String?,
      verifyNoteCount: _noteCount(json['verify_note']),
      kodeIntegrasi: _kodeIntegrasi(json),
      dataFilled: _toDouble(json['data_filled_percentage']),
    );
  }

  factory WaterAsset.fromMataAir(Map<String, dynamic> json) {
    return WaterAsset(
      id: _idFor(AssetCategory.mataAir, json['id']),
      category: AssetCategory.mataAir,
      name: (json['nama_objek'] as String?) ?? 'Mata Air #${json['id']}',
      namaSistem: json['nama_sistem'] as String?,
      lat: _toDouble(json['lat']) ?? 0,
      lng: _toDouble(json['lng']) ?? 0,
      statusOperasi: json['status_operasi'] as String?,
      debit: _toDouble(json['manfaat_debit']),
      manfaatJiwa: json['manfaat_jiwa'] is num
          ? json['manfaat_jiwa'] as num
          : num.tryParse('${json['manfaat_jiwa']}'),
      provinsi: _pickName(json, const ['provinsi'], const ['nm_provinsi']),
      kota: _pickName(json, const ['kota'], const ['nm_kota']),
      kecamatan: _pickName(json, const ['kecamatan'], const ['nm_kecamatan']),
      kelurahan: _pickName(json, const ['kelurahan'], const ['nm_kelurahan']),
      balai: _pickName(json, const ['balai'], const ['nm_balai']),
      fotoUrl: json['aset_foto'] as String?,
      namaCat: json['nama_cat'] as String?,
      verifyStatus: json['verify_status'] as String?,
      verifyNoteCount: _noteCount(json['verify_note']),
      kodeIntegrasi: _kodeIntegrasi(json),
      dataFilled: _toDouble(json['data_filled_percentage']),
    );
  }

  factory WaterAsset.fromSungai(Map<String, dynamic> json) {
    return WaterAsset(
      id: _idFor(AssetCategory.intakeSungai, json['id']),
      category: AssetCategory.intakeSungai,
      name:
          (json['nama_objek'] as String?) ??
          (json['nama_sungai'] as String?) ??
          'Intake #${json['id']}',
      namaSistem: json['nama_sistem'] as String?,
      lat: _toDouble(json['lat']) ?? 0,
      lng: _toDouble(json['lng']) ?? 0,
      statusOperasi: json['status_operasi'] as String?,
      debit: _toDouble(json['manfaat_debit']),
      manfaatJiwa: json['manfaat_jiwa'] is num
          ? json['manfaat_jiwa'] as num
          : num.tryParse('${json['manfaat_jiwa']}'),
      provinsi: _pickName(json, const ['provinsi'], const ['nm_provinsi']),
      kota: _pickName(json, const ['kota'], const ['nm_kota']),
      kecamatan: _pickName(json, const ['kecamatan'], const ['nm_kecamatan']),
      kelurahan: _pickName(json, const ['kelurahan'], const ['nm_kelurahan']),
      balai: _pickName(json, const ['balai'], const ['nm_balai']),
      fotoUrl: json['aset_foto'] as String?,
      verifyStatus: json['verify_status'] as String?,
      verifyNoteCount: _noteCount(json['verify_note']),
      kodeIntegrasi: _kodeIntegrasi(json),
      dataFilled: _toDouble(json['data_filled_percentage']),
    );
  }

  factory WaterAsset.fromPahAbsah(Map<String, dynamic> json) {
    return WaterAsset(
      id: _idFor(AssetCategory.pahAbsah, json['id']),
      category: AssetCategory.pahAbsah,
      name: (json['nama_objek'] as String?) ?? 'PAH-ABSAH #${json['id']}',
      lat: _toDouble(json['lat']) ?? 0,
      lng: _toDouble(json['lng']) ?? 0,
      statusOperasi: json['status_operasi'] as String?,
      provinsi: _pickName(json, const ['provinsi'], const ['nm_provinsi']),
      kota: _pickName(json, const ['kota'], const ['nm_kota']),
      kecamatan: _pickName(json, const ['kecamatan'], const ['nm_kecamatan']),
      kelurahan: _pickName(json, const ['kelurahan'], const ['nm_kelurahan']),
      balai: _pickName(json, const ['balai'], const ['nm_balai']),
      fotoUrl: json['aset_foto'] as String?,
      verifyStatus: json['verify_status'] as String?,
      verifyNoteCount: _noteCount(json['verify_note']),
      kodeIntegrasi: _kodeIntegrasi(json),
      dataFilled: _toDouble(json['data_filled_percentage']),
    );
  }

  /// Tabel embung memakai kolom sendiri: `nama_infrastruktur`,
  /// `latitude`/`longitude`, wilayah berupa teks (`provinsi`,
  /// `kota_kabupaten`, ...) dan `wrdc_id` sebagai kode integrasi.
  factory WaterAsset.fromEmbung(Map<String, dynamic> json) {
    final name = _pickString(json, const [
      'nama_infrastruktur',
      'nama_embung',
      'nama_objek',
      'nama',
    ]);
    return WaterAsset(
      id: _idFor(AssetCategory.embung, json['id']),
      category: AssetCategory.embung,
      name: name ?? 'Embung #${json['id']}',
      lat: _toDouble(json['lat']) ?? _toDouble(json['latitude']) ?? 0,
      lng: _toDouble(json['lng']) ?? _toDouble(json['longitude']) ?? 0,
      statusOperasi: json['status_operasi'] as String?,
      debit:
          _toDouble(json['manfaat_debit']) ??
          _toDouble(json['debit']) ??
          _toDouble(json['volume']),
      manfaatJiwa: json['manfaat_jiwa'] is num
          ? json['manfaat_jiwa'] as num
          : num.tryParse('${json['manfaat_jiwa']}'),
      provinsi: _pickName(
        json,
        const ['provinsi'],
        const ['nm_provinsi', 'provinsi', 'wrdc_provinsi'],
      ),
      kota: _pickName(
        json,
        const ['kota', 'kabupaten'],
        const ['nm_kota', 'kota_kabupaten', 'nm_kabupaten', 'wrdc_kabupaten'],
      ),
      kecamatan: _pickName(
        json,
        const ['kecamatan'],
        const ['nm_kecamatan', 'kecamatan', 'wrdc_kecamatan'],
      ),
      kelurahan: _pickName(
        json,
        const ['kelurahan', 'desa'],
        const ['nm_kelurahan', 'kelurahan', 'nm_desa', 'wrdc_desa'],
      ),
      balai: _pickName(
        json,
        const ['balai'],
        const ['nm_balai', 'nama_balai', 'pengelola'],
      ),
      fotoUrl: json['aset_foto'] as String?,
      namaCat: json['nama_cat'] as String?,
      verifyStatus: json['verify_status'] as String?,
      verifyNoteCount: _noteCount(json['verify_note']),
      kodeIntegrasi:
          _kodeIntegrasi(json) ?? _pickString(json, const ['wrdc_id']),
      dataFilled: _toDouble(json['data_filled_percentage']),
      volumeM3: _toDouble(json['volume_infrastruktur_desain_m3']),
    );
  }

  factory WaterAsset.fromJson(
    AssetCategory category,
    Map<String, dynamic> json,
  ) {
    return switch (category) {
      AssetCategory.sumur => WaterAsset.fromSumur(json),
      AssetCategory.mataAir => WaterAsset.fromMataAir(json),
      AssetCategory.intakeSungai => WaterAsset.fromSungai(json),
      AssetCategory.pahAbsah => WaterAsset.fromPahAbsah(json),
      AssetCategory.embung => WaterAsset.fromEmbung(json),
    };
  }
}

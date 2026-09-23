import 'package:flutter/material.dart';

enum AssetCategory { sumur, mataAir, intakeSungai, pahAbsah }

extension AssetCategoryInfo on AssetCategory {
  String get label => switch (this) {
        AssetCategory.sumur => 'Sumur',
        AssetCategory.mataAir => 'Mata Air',
        AssetCategory.intakeSungai => 'Intake Sungai',
        AssetCategory.pahAbsah => 'PAH-ABSAH',
      };

  String get apiPath => switch (this) {
        AssetCategory.sumur => '/api/v2/private/sumur/',
        AssetCategory.mataAir => '/api/v2/private/mataAir/',
        AssetCategory.intakeSungai => '/api/v2/private/sungai/',
        AssetCategory.pahAbsah => '/api/v2/private/penampunganAirHujan/',
      };

  Color get color => switch (this) {
        AssetCategory.sumur => const Color(0xFF9C6B3E),
        AssetCategory.mataAir => const Color(0xFF1976D2),
        AssetCategory.intakeSungai => const Color(0xFF12897E),
        AssetCategory.pahAbsah => const Color(0xFF7E57C2),
      };

  Color get softColor => switch (this) {
        AssetCategory.sumur => const Color(0xFFF3E6D8),
        AssetCategory.mataAir => const Color(0xFFDCEBFB),
        AssetCategory.intakeSungai => const Color(0xFFDBF1EE),
        AssetCategory.pahAbsah => const Color(0xFFEAE2F7),
      };

  IconData get icon => switch (this) {
        AssetCategory.sumur => Icons.water_drop,
        AssetCategory.mataAir => Icons.waves_rounded,
        AssetCategory.intakeSungai => Icons.water,
        AssetCategory.pahAbsah => Icons.cloud_outlined,
      };

  bool get supportsPagination => this != AssetCategory.pahAbsah;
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
    this.manfaatJiwa,
    this.provinsi,
    this.kota,
    this.kecamatan,
    this.kelurahan,
    this.balai,
    this.fotoUrl,
  });

  final String id;
  final AssetCategory category;
  final String name;
  final double lat;
  final double lng;
  final String? statusOperasi;
  final double? debit;
  final num? manfaatJiwa;
  final String? provinsi;
  final String? kota;
  final String? kecamatan;
  final String? kelurahan;
  final String? balai;
  final String? fotoUrl;

  String get alamat {
    final parts = [kelurahan, kecamatan, kota, provinsi].where((p) => p != null && p.isNotEmpty);
    return parts.isEmpty ? '-' : parts.join(', ');
  }

  bool get hasValidCoordinates =>
      lat.isFinite && lng.isFinite && lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180 && !(lat == 0 && lng == 0);

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static String _idFor(AssetCategory category, dynamic rawId) => '${category.name}-$rawId';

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
      debit: _toDouble(json['debit_andalan']) ?? _toDouble(json['debit_awal']),
      manfaatJiwa: json['manfaat_jiwa'] is num ? json['manfaat_jiwa'] as num : num.tryParse('${json['manfaat_jiwa']}'),
      provinsi: json['wrdc_provinsi'] as String?,
      kota: json['wrdc_kabupaten'] as String?,
      kecamatan: json['wrdc_kecamatan'] as String?,
      kelurahan: json['wrdc_desa'] as String?,
      balai: (json['balai'] as Map<String, dynamic>?)?['nama'] as String?,
      fotoUrl: json['aset_foto'] as String?,
    );
  }

  factory WaterAsset.fromMataAir(Map<String, dynamic> json) {
    return WaterAsset(
      id: _idFor(AssetCategory.mataAir, json['id']),
      category: AssetCategory.mataAir,
      name: (json['nama_objek'] as String?) ?? 'Mata Air #${json['id']}',
      lat: _toDouble(json['lat']) ?? 0,
      lng: _toDouble(json['lng']) ?? 0,
      statusOperasi: json['status_operasi'] as String?,
      debit: _toDouble(json['manfaat_debit']),
      manfaatJiwa: json['manfaat_jiwa'] is num ? json['manfaat_jiwa'] as num : num.tryParse('${json['manfaat_jiwa']}'),
      provinsi: (json['provinsi'] as Map<String, dynamic>?)?['nama'] as String?,
      kota: (json['kota'] as Map<String, dynamic>?)?['nama'] as String?,
      kecamatan: (json['kecamatan'] as Map<String, dynamic>?)?['nama'] as String?,
      kelurahan: (json['kelurahan'] as Map<String, dynamic>?)?['nama'] as String?,
      balai: (json['balai'] as Map<String, dynamic>?)?['nama'] as String?,
      fotoUrl: json['aset_foto'] as String?,
    );
  }

  factory WaterAsset.fromSungai(Map<String, dynamic> json) {
    return WaterAsset(
      id: _idFor(AssetCategory.intakeSungai, json['id']),
      category: AssetCategory.intakeSungai,
      name: (json['nama_objek'] as String?) ?? (json['nama_sungai'] as String?) ?? 'Intake #${json['id']}',
      lat: _toDouble(json['lat']) ?? 0,
      lng: _toDouble(json['lng']) ?? 0,
      statusOperasi: json['status_operasi'] as String?,
      debit: _toDouble(json['manfaat_debit']),
      manfaatJiwa: json['manfaat_jiwa'] is num ? json['manfaat_jiwa'] as num : num.tryParse('${json['manfaat_jiwa']}'),
      provinsi: (json['provinsi'] as Map<String, dynamic>?)?['nama'] as String?,
      kota: (json['kota'] as Map<String, dynamic>?)?['nama'] as String?,
      kecamatan: (json['kecamatan'] as Map<String, dynamic>?)?['nama'] as String?,
      kelurahan: (json['kelurahan'] as Map<String, dynamic>?)?['nama'] as String?,
      balai: (json['balai'] as Map<String, dynamic>?)?['nama'] as String?,
      fotoUrl: json['aset_foto'] as String?,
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
      provinsi: json['nm_provinsi'] as String?,
      kota: json['nm_kota'] as String?,
      kecamatan: json['nm_kecamatan'] as String?,
      kelurahan: json['nm_kelurahan'] as String?,
      balai: json['nm_balai'] as String?,
      fotoUrl: json['aset_foto'] as String?,
    );
  }

  factory WaterAsset.fromJson(AssetCategory category, Map<String, dynamic> json) {
    return switch (category) {
      AssetCategory.sumur => WaterAsset.fromSumur(json),
      AssetCategory.mataAir => WaterAsset.fromMataAir(json),
      AssetCategory.intakeSungai => WaterAsset.fromSungai(json),
      AssetCategory.pahAbsah => WaterAsset.fromPahAbsah(json),
    };
  }
}

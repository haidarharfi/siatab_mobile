import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../intake_sungai/doc_watermark.dart';
import '../intake_sungai/operator_doc.dart';

/// Logika dokumentasi (File & Dokumentasi) yang dipakai ulang oleh
/// form intake sungai maupun PAH/ABSAH: picker asli + watermark foto +
/// simpan lokal di HP (belum upload server).
mixin DokumenMixin on ChangeNotifier {
  /// Kategori dokumentasi sesuai spek (File & Dokumentasi).
  static const dokumenKategori = [
    'Aset Foto',
    'Aset Video',
    'GeoJSON',
    'Detail Sebelum Rehab',
    'Detail Item Rehab',
    'Media Lain',
  ];

  /// Daftar kategori aktif — bisa di-override (misal Embung punya 11 kategori).
  List<String> get docCategories => dokumenKategori;

  /// WAJIB dipanggil dari konstruktor host (setelah super) karena
  /// [docCategories] bisa di-override dan tidak bisa dipakai di initializer.
  late final Map<String, List<OperatorDoc>> dokumen = {
    for (final k in docCategories) k: [],
  };

  bool dokumenLoading = false;

  static const minimalDokumen = 1;

  int get dokumenKategoriTerisi =>
      dokumen.values.where((list) => list.isNotEmpty).length;

  int get dokumenTotal =>
      dokumen.values.fold(0, (sum, list) => sum + list.length);

  bool get dokumenMemenuhiMinimal => dokumenTotal >= minimalDokumen;

  /// Koordinat untuk watermark — diimplementasikan host dari field lat/lng.
  double? get latNum;
  double? get lngNum;

  OperatorDoc _docDariFile(File file, {required bool isImage}) {
    return OperatorDoc(
      id: '${DateTime.now().microsecondsSinceEpoch}',
      nama: file.path.split(Platform.pathSeparator).last,
      path: file.path,
      waktu: DateTime.now(),
      ukuranBytes: file.existsSync() ? file.lengthSync() : null,
      isImage: isImage,
      lat: latNum,
      lng: lngNum,
    );
  }

  void clearDokumen() {
    for (final list in dokumen.values) {
      list.clear();
    }
    dokumenLoading = false;
  }

  List<OperatorDoc> _listOf(String kategori) =>
      dokumen.putIfAbsent(kategori, () => []);

  /// Foto dari kamera/galeri → watermark tanggal+koordinat → simpan lokal.
  /// Mengembalikan pesan hasil untuk SnackBar.
  Future<String> tambahFoto(
    ImageSource source, {
    String kategori = 'Aset Foto',
  }) async {
    dokumenLoading = true;
    notifyListeners();
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 85,
      );
      if (picked == null) return 'Pemilihan foto dibatalkan.';
      final watermarked = await watermarkFoto(
        srcPath: picked.path,
        waktu: DateTime.now(),
        lat: latNum,
        lng: lngNum,
      );
      _listOf(kategori).add(_docDariFile(watermarked, isImage: true));
      return 'Foto ditambahkan + watermark tanggal & koordinat.';
    } catch (_) {
      return 'Gagal menambahkan foto. Coba lagi.';
    } finally {
      dokumenLoading = false;
      notifyListeners();
    }
  }

  /// Video dari kamera/galeri (tanpa watermark).
  Future<String> tambahVideo({String kategori = 'Aset Video'}) async {
    dokumenLoading = true;
    notifyListeners();
    try {
      final picked = await ImagePicker().pickVideo(source: ImageSource.gallery);
      if (picked == null) return 'Pemilihan video dibatalkan.';
      _listOf(kategori).add(_docDariFile(File(picked.path), isImage: false));
      return 'Video ditambahkan.';
    } catch (_) {
      return 'Gagal menambahkan video. Coba lagi.';
    } finally {
      dokumenLoading = false;
      notifyListeners();
    }
  }

  /// Berkas spasial GeoJSON/KML/JSON.
  Future<String> tambahGeojson({String kategori = 'GeoJSON'}) async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['geojson', 'json', 'kml'],
      );
      if (files.isEmpty || files.single.path == null) {
        return 'Pemilihan berkas dibatalkan.';
      }
      final file = File(files.single.path!);
      _listOf(kategori).add(_docDariFile(file, isImage: false));
      return 'Berkas GeoJSON ditambahkan.';
    } catch (_) {
      return 'Gagal menambahkan berkas. Coba lagi.';
    } finally {
      notifyListeners();
    }
  }

  /// Berkas umum untuk kategori dokumentasi lainnya.
  Future<String> tambahBerkas(String kategori) async {
    try {
      final files = await FilePicker.pickFiles();
      if (files.isEmpty || files.single.path == null) {
        return 'Pemilihan berkas dibatalkan.';
      }
      final file = File(files.single.path!);
      final name = file.path.toLowerCase();
      final isImage =
          name.endsWith('.jpg') ||
          name.endsWith('.jpeg') ||
          name.endsWith('.png');
      _listOf(kategori).add(_docDariFile(file, isImage: isImage));
      return 'Berkas ditambahkan ke $kategori.';
    } catch (_) {
      return 'Gagal menambahkan berkas. Coba lagi.';
    } finally {
      notifyListeners();
    }
  }

  void hapusDokumen(String kategori, String id) {
    _listOf(kategori).removeWhere((d) => d.id == id);
    notifyListeners();
  }
}

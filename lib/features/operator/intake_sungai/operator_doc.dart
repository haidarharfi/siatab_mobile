/// Satu berkas dokumentasi milik form intake (disimpan lokal di HP,
/// belum di-upload ke server).
class OperatorDoc {
  OperatorDoc({
    required this.id,
    required this.nama,
    required this.path,
    required this.waktu,
    this.ukuranBytes,
    this.isImage = false,
    this.lat,
    this.lng,
  });

  final String id;
  final String nama;
  final String path;
  final DateTime waktu;
  final int? ukuranBytes;
  final bool isImage;
  final double? lat;
  final double? lng;

  String get ukuranLabel {
    final bytes = ukuranBytes;
    if (bytes == null) return '';
    if (bytes >= 1048576) return '${(bytes / 1048576).toStringAsFixed(1)} MB';
    if (bytes >= 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '$bytes B';
  }
}

/// Berkas pada record verifikasi (`grouped_files` dari `GET /api/{model}/{id}/edit`),
/// mengikuti kartu "Aset Foto" & "Data Teknis Sumur" di `FormVerify.vue`.
class VerificationFile {
  const VerificationFile({
    required this.url,
    required this.previewUrl,
    required this.name,
    this.mimeType,
    this.size = 0,
  });

  final String url;
  final String previewUrl;
  final String name;
  final String? mimeType;
  final int size;

  static const _imageExt = ['.jpg', '.jpeg', '.png', '.gif', '.webp', '.bmp'];

  bool get isImage {
    final mime = (mimeType ?? '').toLowerCase();
    if (mime.startsWith('image/')) return true;
    if (mime.isNotEmpty) return false;
    final path = Uri.tryParse(url)?.path.toLowerCase() ?? url.toLowerCase();
    return _imageExt.any(path.endsWith);
  }

  bool get isPdf =>
      (mimeType ?? '').toLowerCase() == 'application/pdf' ||
      url.toLowerCase().split('?').first.endsWith('.pdf');

  /// "application/pdf • 1.2 MB" (sama dengan `getFileMeta` website).
  String get meta {
    final parts = [
      if ((mimeType ?? '').isNotEmpty) mimeType!,
      if (size > 0) formatFileSize(size),
    ];
    return parts.isEmpty ? 'File lampiran' : parts.join(' • ');
  }
}

String formatFileSize(int bytes) {
  if (bytes <= 0) return '';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

String _str(Object? v) => v == null ? '' : '$v'.trim();

/// URL relatif (`/storage/...`) dijadikan absolut terhadap [baseUrl].
String absoluteFileUrl(String url, String baseUrl) {
  if (url.isEmpty || url.startsWith('http://') || url.startsWith('https://')) {
    return url;
  }
  final base = baseUrl.endsWith('/')
      ? baseUrl.substring(0, baseUrl.length - 1)
      : baseUrl;
  return url.startsWith('/') ? '$base$url' : '$base/$url';
}

/// `grouped_files[group]`; backend mengirim `[]` (bukan map) bila kosong.
List<Map<String, dynamic>> _group(Map<String, dynamic> record, String group) {
  final grouped = record['grouped_files'];
  if (grouped is! Map) return const [];
  final items = grouped[group];
  if (items is! List) return const [];
  return [
    for (final e in items)
      if (e is Map) Map<String, dynamic>.from(e),
  ];
}

VerificationFile? _fromGrouped(Map<String, dynamic> f, String baseUrl) {
  final url = absoluteFileUrl(_str(f['url']), baseUrl);
  final preview = absoluteFileUrl(_str(f['preview_url']), baseUrl);
  if (url.isEmpty && preview.isEmpty) return null;
  return VerificationFile(
    url: url.isEmpty ? preview : url,
    previewUrl: preview.isEmpty ? url : preview,
    name: _str(f['filename']).isNotEmpty
        ? _str(f['filename'])
        : (_str(f['name']).isNotEmpty ? _str(f['name']) : 'Lampiran'),
    mimeType: _str(f['mime_type']).isEmpty ? null : _str(f['mime_type']),
    size: int.tryParse(_str(f['size'])) ?? 0,
  );
}

/// Foto aset: `images` lama + `grouped_files.aset_foto`, tanpa duplikat URL
/// (sama dengan `loadImages()` di FormVerify.vue).
List<VerificationFile> assetPhotosOf(
  Map<String, dynamic> record,
  String baseUrl,
) {
  final result = <VerificationFile>[];
  final seen = <String>{};
  void add(VerificationFile? f) {
    if (f == null || f.previewUrl.isEmpty || !seen.add(f.previewUrl)) return;
    result.add(f);
  }

  final images = record['images'];
  if (images is List) {
    for (final img in images) {
      if (img is! Map) continue;
      final url = absoluteFileUrl(
        [
          img['fileUrlPath'],
          img['file_url_path'],
          img['url'],
          img['preview_url'],
        ].map(_str).firstWhere((s) => s.isNotEmpty, orElse: () => ''),
        baseUrl,
      );
      if (url.isEmpty) continue;
      add(
        VerificationFile(
          url: url,
          previewUrl: url,
          name: _str(img['filename_ori']).isNotEmpty
              ? _str(img['filename_ori'])
              : _str(img['filename']),
          mimeType: 'image/*',
        ),
      );
    }
  }
  for (final f in _group(record, 'aset_foto')) {
    add(_fromGrouped(f, baseUrl));
  }
  return result;
}

/// Dokumen di kolom "Data Teknis Sumur" saja (bukan History Pemeliharaan,
/// GeoJSON, dll.), sama dengan `technicalFiles` di FormVerify.vue.
List<VerificationFile> technicalFilesOf(
  Map<String, dynamic> record,
  String baseUrl,
) => [
  for (final f in _group(record, 'data_teknis_sumur'))
    ?_fromGrouped(f, baseUrl),
];

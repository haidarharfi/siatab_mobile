import 'package:flutter_test/flutter_test.dart';
import 'package:siatab_mobile/models/verification_files.dart';

const base = 'https://siatab.example';

void main() {
  test('aset foto dari images + grouped_files.aset_foto tanpa duplikat', () {
    final record = {
      'images': [
        {'file_url_path': '$base/storage/a.jpg', 'filename_ori': 'a.jpg'},
      ],
      'grouped_files': {
        'aset_foto': [
          {'url': '$base/storage/a.jpg', 'preview_url': '$base/storage/a.jpg'},
          {
            'url': '/storage/b.png',
            'filename': 'b.png',
            'mime_type': 'image/png',
            'size': 2048,
          },
        ],
        'data_teknis_sumur': [
          {
            'url': '/storage/dt.pdf',
            'filename': 'Data teknis.pdf',
            'mime_type': 'application/pdf',
            'size': 1572864,
          },
        ],
        'history_pemeliharaan': [
          {'url': '/storage/h.pdf', 'filename': 'h.pdf'},
        ],
      },
    };
    final photos = assetPhotosOf(record, base);
    expect(photos.map((p) => p.previewUrl), [
      '$base/storage/a.jpg',
      '$base/storage/b.png',
    ]);
    expect(photos.last.meta, 'image/png • 2.0 KB');

    final docs = technicalFilesOf(record, base);
    expect(docs, hasLength(1));
    expect(docs.single.url, '$base/storage/dt.pdf');
    expect(docs.single.isPdf, isTrue);
    expect(docs.single.isImage, isFalse);
    expect(docs.single.meta, 'application/pdf • 1.5 MB');
  });

  test('grouped_files kosong dikirim sebagai [] oleh backend', () {
    final record = {'grouped_files': <dynamic>[], 'images': <dynamic>[]};
    expect(assetPhotosOf(record, base), isEmpty);
    expect(technicalFilesOf(record, base), isEmpty);
  });

  test('jenis file dari ekstensi bila mime kosong', () {
    final docs = technicalFilesOf({
      'grouped_files': {
        'data_teknis_sumur': [
          {'url': '$base/storage/foto.JPG?v=1'},
        ],
      },
    }, base);
    expect(docs.single.isImage, isTrue);
    expect(docs.single.name, 'Lampiran');
  });
}

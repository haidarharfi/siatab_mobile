import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

/// Menempel watermark tanggal + koordinat ke foto, sekaligus mengompresi.
/// Mengembalikan file baru di direktori cache (file asli tidak diubah).
Future<File> watermarkFoto({
  required String srcPath,
  required DateTime waktu,
  double? lat,
  double? lng,
}) async {
  final bytes = await File(srcPath).readAsBytes();
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw StateError('Tidak dapat membaca gambar.');
  }

  // Batasi lebar agar ringan (kompresi dimensi).
  final resized = decoded.width > 1920
      ? img.copyResize(decoded, width: 1920)
      : decoded;

  final w = resized.width;
  final h = resized.height;
  const barH = 76;

  img.fillRect(
    resized,
    x1: 0,
    y1: h - barH,
    x2: w - 1,
    y2: h - 1,
    color: img.ColorRgba8(0, 0, 0, 170),
  );

  final tanggal = DateFormat('dd MMM yyyy HH:mm').format(waktu);
  final koordinat = (lat != null && lng != null)
      ? '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}'
      : 'SIATAB Mobile';

  img.drawString(
    resized,
    'SIATAB  •  $tanggal',
    font: img.arial24,
    x: 16,
    y: h - barH + 10,
    color: img.ColorRgb8(255, 255, 255),
  );
  img.drawString(
    resized,
    koordinat,
    font: img.arial24,
    x: 16,
    y: h - barH + 40,
    color: img.ColorRgb8(255, 200, 80),
  );

  final out = img.encodeJpg(resized, quality: 80);
  final dir = await getTemporaryDirectory();
  final file = File(
    '${dir.path}/siatab_${DateFormat('yyyyMMdd_HHmmss').format(waktu)}.jpg',
  );
  await file.writeAsBytes(out, flush: true);
  return file;
}

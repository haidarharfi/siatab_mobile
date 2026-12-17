import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/app_success_overlay.dart';
import '../../../data/infrastructure_submit_service.dart';
import '../../../data/master_data_repository.dart';
import '../../../data/water_asset_repository.dart';
import '../intake_sungai/operator_doc.dart';

/// Data siap kirim dari satu form (field + berkas per kategori server).
class SubmitPayload {
  const SubmitPayload({required this.fields, this.files = const {}});

  final Map<String, Object?> fields;
  final Map<String, List<File>> files;
}

/// Kesalahan saat menyiapkan data (mis. nama balai tidak ditemukan di server).
class PayloadException implements Exception {
  PayloadException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Id data master pilihan form.
class MasterIds {
  const MasterIds({this.balai, this.ws, this.das});

  final int? balai;
  final int? ws;
  final int? das;
}

/// Nama Balai/WS/DAS pilihan form → id server. Gagal bila nama terisi
/// tetapi tidak ada di data master (mis. data master berubah).
Future<MasterIds> resolveMasterIds(
  MasterDataRepository master, {
  String? balai,
  String? ws,
  String? das,
}) async {
  Future<int?> find(MasterKind kind, String? nama) async {
    if (nama == null || nama.trim().isEmpty) return null;
    final id = await master.idOf(kind, nama);
    if (id == null) {
      throw PayloadException(
        '${kind.label} "$nama" tidak ditemukan di server.',
      );
    }
    return id;
  }

  return MasterIds(
    balai: await find(MasterKind.balai, balai),
    ws: await find(MasterKind.wilayahSungai, ws),
    das: await find(MasterKind.das, das),
  );
}

/// `detail.kondisi` dari pilihan kartu kondisi: `{key: {kondisi, keterangan}}`.
/// Key boleh bertingkat dengan titik, mis. `air_baku.hidran_umum`.
Map<String, Object?> kondisiPayload(
  Map<String, String> labelToKey,
  Map<String, String?> kondisi,
  Map<String, TextEditingController> keterangan,
) {
  final result = <String, Object?>{};
  labelToKey.forEach((label, key) {
    final value = {
      'kondisi': kondisi[label],
      'keterangan': keterangan[label]?.text.trim(),
    };
    final parts = key.split('.');
    var node = result;
    for (final part in parts.take(parts.length - 1)) {
      node =
          node.putIfAbsent(part, () => <String, Object?>{})
              as Map<String, Object?>;
    }
    node[parts.last] = value;
  });
  return result;
}

/// Kelompokkan dokumen form (label app) ke kategori file server.
Map<String, List<File>> filesByServerCategory(
  Map<String, List<OperatorDoc>> dokumen,
  Map<String, String> labelToServer,
) {
  final result = <String, List<File>>{};
  dokumen.forEach((label, docs) {
    final category = labelToServer[label];
    if (category == null || docs.isEmpty) return;
    result.putIfAbsent(category, () => []).addAll([
      for (final doc in docs) File(doc.path),
    ]);
  });
  return result;
}

/// Alur tombol Simpan: konfirmasi → kirim → sukses (tutup form & muat ulang
/// daftar) atau tampilkan pesan gagal (form tetap terbuka, isian aman).
Future<void> kirimKeServer(
  BuildContext context, {
  required String label,
  required String model,
  required Future<SubmitPayload> Function() buildPayload,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text('Kirim data $label?'),
      content: const Text(
        'Data akan dikirim ke server SIATAB dan masuk antrean verifikasi.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Periksa lagi'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Kirim'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  final service = context.read<InfrastructureSubmitService>();
  final repository = context.read<WaterAssetRepository>();
  final navigator = Navigator.of(context);

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.6),
            ),
            SizedBox(width: 16),
            Expanded(child: Text('Mengirim data ke server...')),
          ],
        ),
      ),
    ),
  );

  SubmitResult result;
  try {
    final payload = await buildPayload();
    result = await service.submit(
      model: model,
      fields: payload.fields,
      files: payload.files,
    );
  } on PayloadException catch (e) {
    result = SubmitResult.failed(e.message);
  } catch (_) {
    result = SubmitResult.failed('Gagal menyiapkan data untuk dikirim.');
  }

  navigator.pop(); // tutup dialog progres
  if (!context.mounted) return;

  if (!result.success) {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Data belum terkirim'),
        content: SingleChildScrollView(child: Text(result.message)),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
    return;
  }

  await showSuccessOverlay(context, message: 'Data $label terkirim');
  // Muat ulang daftar supaya data baru langsung muncul.
  repository.refresh();
  if (context.mounted) navigator.maybePop();
}

import '../models/water_asset.dart';

/// Kualitas data untuk layar verifikasi — port dari website
/// (`src/utils/infraQuality.js` untuk anomali dan `src/utils/mandatoryFields.js`
/// untuk kelengkapan kolom wajib), supaya temuan di mobile sama dengan web.

String _norm(Object? v) => (v == null ? '' : '$v').trim().toLowerCase();

String _infraKey(AssetCategory c) => switch (c) {
  AssetCategory.sumur => 'sumur',
  AssetCategory.mataAir => 'mata_air',
  AssetCategory.intakeSungai => 'intake_sungai',
  AssetCategory.pahAbsah => 'pah_absah',
  AssetCategory.embung => 'embung',
};

List<String> coordinateKeys(AssetCategory c) =>
    c == AssetCategory.embung ? ['latitude', 'longitude'] : ['lat', 'lng'];

bool isValidCoordinate(Object? lat, Object? lng) {
  if (lat == null || lng == null) return false;
  final latStr = '$lat'.trim();
  final lngStr = '$lng'.trim();
  if (latStr.isEmpty || lngStr.isEmpty) return false;
  final pattern = RegExp(r'^-?\d+(\.\d+)?$');
  if (!pattern.hasMatch(latStr) || !pattern.hasMatch(lngStr)) return false;
  final la = double.parse(latStr);
  final ln = double.parse(lngStr);
  return la >= -90 && la <= 90 && ln >= -180 && ln <= 180;
}

String _markerStatus(Object? statusOperasi) {
  final s = _norm(statusOperasi);
  if (s.contains('tidak aktif') || s.contains('nonaktif')) return 'tidakAktif';
  if (s.contains('operasi') && !s.contains('tidak')) return 'operasi';
  return 'non';
}

String _markerCondition(Object? kondisi) =>
    _norm(kondisi).contains('rusak berat') ? 'rusakBerat' : 'baik';

Object? valueAtPath(Object? data, String path) {
  Object? cur = data;
  for (final key in path.split('.')) {
    if (cur is Map) {
      cur = cur[key];
    } else {
      return null;
    }
  }
  return cur;
}

String? _summary(List<Object?> values) {
  final list = [
    for (final v in values)
      if (v != null && '$v'.trim().isNotEmpty) '$v'.trim(),
  ];
  if (list.isEmpty) return null;
  if (list.any((v) => v.toLowerCase() == 'rusak berat')) return 'Rusak Berat';
  if (list.any((v) => v.toLowerCase() == 'rusak ringan')) return 'Rusak Ringan';
  return 'Baik';
}

List<MapEntry<String, Object?>> _collectKondisi(Object? value, String prefix) {
  if (value is! Map) return const [];
  final out = <MapEntry<String, Object?>>[];
  value.forEach((key, child) {
    if (key == 'kondisi' && (child is String || child is num)) {
      out.add(MapEntry('$prefix.kondisi', child));
      return;
    }
    if (child is Map) out.addAll(_collectKondisi(child, '$prefix.$key'));
  });
  return out;
}

const _kondisiPaths = {
  'sumur': [
    'sumur',
    'pompa',
    'rumah_pompa',
    'air_baku.pipa_saluran',
    'air_tanah.pipa_saluran',
    'penggerak',
  ],
  'mata_air': [
    'broncaptering',
    'reservoir',
    'hidran_umum',
    'pipa_saluran_air_baku',
    'pipa_saluran_air_tanah',
  ],
};

List<MapEntry<String, Object?>> _kondisiEntries(
  String infraKey,
  Map<String, dynamic> row,
) {
  if (infraKey == 'embung') {
    return [MapEntry('status_infrastruktur', row['status_infrastruktur'])];
  }
  final kondisi = valueAtPath(row, 'detail.kondisi');
  final curated = _kondisiPaths[infraKey];
  if (curated != null) {
    return [
      for (final base in curated)
        MapEntry(
          'detail.kondisi.$base.kondisi',
          valueAtPath(kondisi, '$base.kondisi'),
        ),
    ];
  }
  return _collectKondisi(kondisi, 'detail.kondisi');
}

String? _kondisiKesimpulan(String infraKey, Map<String, dynamic> row) {
  if (infraKey == 'embung') {
    final text = '${row['status_infrastruktur'] ?? ''}'.trim();
    if (text.isEmpty) return null;
    return _norm(text).contains('hilang') ? 'Rusak Berat' : text;
  }
  return _summary([for (final e in _kondisiEntries(infraKey, row)) e.value]);
}

enum AnomalySeverity { red, orange }

class Anomaly {
  const Anomaly({
    required this.id,
    required this.severity,
    required this.title,
    required this.description,
    required this.fields,
  });

  final String id;
  final AnomalySeverity severity;
  final String title;
  final String description;
  final List<String> fields;
}

const _labels = {
  'status_kondisi_kosong': 'Status & kondisi kosong',
  'status_kosong': 'Status operasi kosong',
  'kondisi_kosong': 'Kondisi kosong',
  'operasi_rusak_berat': 'Operasi tapi kondisi rusak berat',
  'tidak_operasi_baik_ringan': 'Tidak operasi tapi kondisi baik/ringan',
  'tidak_aktif_rusak_berat': 'Tidak aktif dengan kondisi rusak berat',
};

const _descriptions = {
  'status_kondisi_kosong':
      'Status operasi dan kondisi infrastruktur belum diisi.',
  'status_kosong': 'Status operasi belum diisi, padahal kondisinya sudah ada.',
  'kondisi_kosong':
      'Kondisi infrastruktur belum diisi, padahal status operasinya sudah ada.',
  'operasi_rusak_berat':
      'Infrastruktur rusak berat biasanya tidak bisa beroperasi. Salah satu nilai perlu dikoreksi.',
  'tidak_operasi_baik_ringan':
      'Kondisi baik/rusak ringan tapi tidak beroperasi. Cek apakah status operasi atau kondisinya yang salah.',
  'tidak_aktif_rusak_berat':
      'Perlu dipastikan apakah infrastruktur masih layak dicatat aktif.',
};

/// Daftar anomali satu record (aturan & urutan sama dengan website).
List<Anomaly> detectAnomalies(
  Map<String, dynamic> row,
  AssetCategory category,
) {
  final infraKey = _infraKey(category);
  final kesimpulan = _kondisiKesimpulan(infraKey, row);
  final st = row['status_operasi'];
  final stEmpty = '${st ?? ''}'.trim().isEmpty;
  final kdEmpty = (kesimpulan ?? '').trim().isEmpty;
  final ms = _markerStatus(st);
  final cond = _markerCondition(kesimpulan);

  String? type;
  if (stEmpty && kdEmpty) {
    type = 'status_kondisi_kosong';
  } else if (stEmpty) {
    type = 'status_kosong';
  } else if (kdEmpty) {
    type = 'kondisi_kosong';
  } else if (ms == 'operasi' && cond == 'rusakBerat') {
    type = 'operasi_rusak_berat';
  } else if (ms == 'non' && cond == 'baik') {
    type = 'tidak_operasi_baik_ringan';
  } else if (ms == 'tidakAktif' && cond == 'rusakBerat') {
    type = 'tidak_aktif_rusak_berat';
  }

  final keys = coordinateKeys(category);
  final list = <Anomaly>[];
  if (!isValidCoordinate(row[keys[0]], row[keys[1]])) {
    list.add(
      Anomaly(
        id: 'koordinat_tidak_valid',
        severity: AnomalySeverity.red,
        title: 'Koordinat tidak valid',
        description:
            'Latitude/longitude harus angka desimal dengan titik (mis. -6.914744). Marker tidak bisa tampil di peta.',
        fields: keys,
      ),
    );
  }

  if (type != null) {
    final entries = _kondisiEntries(infraKey, row);
    bool rusakBerat(Object? v) =>
        _norm(v).contains('rusak berat') ||
        (infraKey == 'embung' && _norm(v).contains('hilang'));
    final List<MapEntry<String, Object?>> kondisiFields;
    if (type == 'operasi_rusak_berat' || type == 'tidak_aktif_rusak_berat') {
      kondisiFields = entries.where((e) => rusakBerat(e.value)).toList();
    } else if (type == 'tidak_operasi_baik_ringan') {
      kondisiFields = entries
          .where((e) => '${e.value ?? ''}'.trim().isNotEmpty)
          .toList();
    } else {
      kondisiFields = entries;
    }
    list.add(
      Anomaly(
        id: type,
        severity: type.endsWith('kosong')
            ? AnomalySeverity.red
            : AnomalySeverity.orange,
        title: _labels[type]!,
        description: _descriptions[type]!,
        fields: ['status_operasi', for (final e in kondisiFields) e.key],
      ),
    );
  }
  return list;
}

// ---------------------------------------------------------------------------
// Kelengkapan kolom wajib (mandatoryFields.js)
// ---------------------------------------------------------------------------

String formSettingName(AssetCategory c) => switch (c) {
  AssetCategory.sumur => 'SumurForm',
  AssetCategory.mataAir => 'MataAirForm',
  AssetCategory.intakeSungai => 'SungaiForm',
  AssetCategory.pahAbsah => 'PenampunganAirHujanForm',
  AssetCategory.embung => 'EmbungForm',
};

const _skipFields = {
  'kodefikasi',
  'kode',
  'kode_integrasi_monev',
  'device_awlr_id',
  'device_flow_meter_id',
  'device_water_quality_id',
  'kedalaman_sensor',
  'qsave',
  'data_manfaat.lainnya_keterangan',
};

const _dashWhenEmpty = {'tgl_operasi', 'tanggal_mulai_beroperasi'};

bool isOptionalField(String key) =>
    _skipFields.contains(key) ||
    _dashWhenEmpty.contains(key) ||
    RegExp(r'^detail\.kondisi\..+\.keterangan$').hasMatch(key);

const _noDashOptionFields = {'detail.teknis.jenis_sumur', 'jenis_monitoring'};
const _coordinateFields = {'lat', 'lng', 'latitude', 'longitude'};

const _numericPatternPrefixes = ['^[0-9', r'^-?\d', '^(?:[0-9', '^[^A-Za-z]'];
final _numericLabelUnit = RegExp(
  r'\((m|m2|m²|m3|m³|km²|ha|mdpl|l\/det|l\/detik|unit|rp|kva|ppm|mm\/thn|jam|orang|1:00|m3\/dt|m²\/dt|m2\/dt|mg\/l|◦c|c)\)',
  caseSensitive: false,
);
final _numericLabelPrefix = RegExp(
  r'^(jumlah|luas|volume|tinggi|panjang|lebar|elevasi|kapasitas|debit|biaya|kemiringan|kedalaman)\b',
  caseSensitive: false,
);

String _itemLabel(Map item) {
  final label = item['label'];
  final text = label is Map ? label['text'] : null;
  return '${text ?? item['dataField'] ?? ''}'.trim();
}

bool _isNumericItem(Map item) {
  final editor = item['editorType'];
  if (editor == 'dxNumberBox') return true;
  if (editor != 'dxTextBox') return false;
  final rules = item['validationRules'];
  if (rules is List &&
      rules.any(
        (r) =>
            r is Map &&
            r['type'] == 'pattern' &&
            _numericPatternPrefixes.any(
              (p) => '${r['pattern'] ?? ''}'.startsWith(p),
            ),
      )) {
    return true;
  }
  final label = _itemLabel(item);
  return _numericLabelUnit.hasMatch(label) ||
      _numericLabelPrefix.hasMatch(label);
}

/// text | number | select | master | coordinate | date | skip
String formItemKind(Map item) {
  final field = item['dataField'];
  if (field is! String || field.isEmpty || isOptionalField(field)) {
    return 'skip';
  }
  if (item['visible'] == false || item['template'] != null) return 'skip';
  final options = item['editorOptions'] is Map
      ? item['editorOptions'] as Map
      : const {};
  if (options['readOnly'] == true || options['disabled'] == true) {
    return 'skip';
  }
  if (_coordinateFields.contains(field)) return 'coordinate';
  switch (item['editorType']) {
    case 'dxCheckBox':
      return 'skip';
    case 'dxDateBox':
      return 'date';
    case 'dxSelectBox':
    case 'dxTagBox':
      final hasStatic =
          options['items'] is List || options['dataSource'] is List;
      if (!hasStatic) return 'master';
      return _noDashOptionFields.contains(field) ? 'master' : 'select';
    default:
      return _isNumericItem(item) ? 'number' : 'text';
  }
}

String mandatoryHint(String kind) => switch (kind) {
  'number' => 'Isi "0" jika datanya memang tidak ada.',
  'select' => 'Pilih "-" jika datanya memang tidak ada.',
  'master' => 'Pilih sesuai data yang tersedia.',
  'coordinate' => 'Isi koordinat lokasi yang benar.',
  'date' => 'Isi tanggalnya bila diketahui.',
  'file' => 'Unggah minimal 1 foto.',
  _ => 'Isi "-" jika datanya memang tidak ada.',
};

bool isPlaceholderValue(Object? value) {
  if (value == null) return false;
  final text = '$value'.trim();
  if (text == '-') return true;
  if (text.isEmpty) return false;
  final n = double.tryParse(text.replaceFirst(',', '.'));
  return n != null && n == 0;
}

bool isEmptyValue(Object? value) {
  if (value == null) return true;
  if (value is List) return value.isEmpty;
  if (value is Map) return value.isEmpty;
  return '$value'.trim().isEmpty;
}

/// Satu kolom wajib dari formSetting.
class RequiredField {
  const RequiredField({
    required this.key,
    required this.label,
    required this.group,
    required this.kind,
  });

  final String key;
  final String label;
  final String group;
  final String kind;
}

/// Mengambil kolom wajib dari `formOption.items` formSetting web.
List<RequiredField> requiredFieldsFromForm(List items) {
  final out = <RequiredField>[];
  final seen = <String>{};

  void walk(List list, String group) {
    for (final item in list) {
      if (item is! Map) continue;
      final tabs = item['tabs'];
      if (tabs is List) {
        for (final tab in tabs) {
          if (tab is Map && tab['items'] is List) {
            walk(tab['items'] as List, '${tab['title'] ?? group}');
          }
        }
      }
      final field = item['dataField'];
      if (item['items'] is List && field == null) {
        walk(item['items'] as List, group);
      }
      if (field is String && field.isNotEmpty) {
        final kind = formItemKind(item);
        if (kind != 'skip' && seen.add(field)) {
          out.add(
            RequiredField(
              key: field,
              label: _itemLabel(item).replaceAll(RegExp(r' \*$'), ''),
              group: group,
              kind: kind,
            ),
          );
        }
      }
    }
  }

  walk(items, 'Data');
  return out;
}

class CompletenessReport {
  const CompletenessReport({
    required this.total,
    required this.filled,
    required this.placeholder,
    required this.missing,
  });

  final int total;
  final int filled;
  final int placeholder;

  /// Kolom wajib yang masih kosong, urut sesuai form.
  final List<RequiredField> missing;

  int get empty => missing.length;
  int get withData => filled - placeholder;
  int get percentage => total == 0 ? 0 : (filled * 100) ~/ total;

  /// `good` ≥ 80, `mid` ≥ 50, selain itu `low` (sama dengan web).
  String get tier => percentage >= 80
      ? 'good'
      : percentage >= 50
      ? 'mid'
      : 'low';
}

const _asetFoto = RequiredField(
  key: 'grouped_files.aset_foto',
  label: 'Aset Foto',
  group: 'Dokumentasi',
  kind: 'file',
);

/// Menghitung kelengkapan [record] terhadap [fields] + Aset Foto (wajib).
CompletenessReport computeCompleteness(
  Map<String, dynamic> record,
  List<RequiredField> fields,
) {
  final all = [...fields, if (!fields.any((f) => f.kind == 'file')) _asetFoto];
  var placeholder = 0;
  final missing = <RequiredField>[];
  for (final field in all) {
    final value = valueAtPath(record, field.key);
    if (isEmptyValue(value)) {
      missing.add(field);
    } else if (field.kind != 'file' && isPlaceholderValue(value)) {
      placeholder += 1;
    }
  }
  return CompletenessReport(
    total: all.length,
    filled: all.length - missing.length,
    placeholder: placeholder,
    missing: missing,
  );
}

// ---------------------------------------------------------------------------
// "Susun pesan dari temuan" (composeFindingsMessage di FormVerify.vue)
// ---------------------------------------------------------------------------

/// Teks penutup web untuk bagian kolom kosong.
const findingsFillHint =
    'Semua kolom harus diisi. Jika datanya memang tidak ada: isi "-" untuk '
    'teks, "0" untuk angka, atau pilih "-" pada pilihan. Kolom tanggal diisi '
    'bila diketahui. Aset Foto minimal 1 foto.';

bool _sameField(String formKey, String anomalyField) =>
    formKey == anomalyField ||
    formKey.endsWith('.$anomalyField') ||
    anomalyField.endsWith('.$formKey');

/// "Status Operasi, Kondisi" (maks. 3 label, lalu "…") seperti web.
String anomalyFieldLabels(Anomaly a, List<RequiredField> fields) {
  final labels = <String>[];
  for (final f in a.fields) {
    for (final rf in fields) {
      if (_sameField(rf.key, f) && !labels.contains(rf.label)) {
        labels.add(rf.label);
        break;
      }
    }
  }
  return labels.length > 3
      ? '${labels.take(3).join(', ')}, …'
      : labels.join(', ');
}

/// Judul group tanpa nomor urut tab ("2. Data Teknis" -> "Data Teknis").
String plainGroupTitle(String group) =>
    group.replaceFirst(RegExp(r'^\d+\.\s*'), '');

/// Ringkasan tombol: "1 anomali · 36 kolom kosong".
String findingsSummary(List<Anomaly> anomalies, CompletenessReport? report) => [
  if (anomalies.isNotEmpty) '${anomalies.length} anomali',
  if ((report?.empty ?? 0) > 0) '${report!.empty} kolom kosong',
].join(' · ');

bool hasFindings(List<Anomaly> anomalies, CompletenessReport? report) =>
    anomalies.isNotEmpty || (report?.empty ?? 0) > 0;

/// Pesan siap kirim untuk operator: anomali + kolom wajib yang kosong.
String composeFindingsMessage(
  List<Anomaly> anomalies,
  CompletenessReport? report,
  List<RequiredField> fields,
) {
  final groupOrder = <String, int>{};
  for (final f in fields) {
    groupOrder.putIfAbsent(f.group, () => groupOrder.length);
  }
  int groupIndexOf(Anomaly a) {
    for (final f in a.fields) {
      for (final rf in fields) {
        if (_sameField(rf.key, f)) return groupOrder[rf.group] ?? 99;
      }
    }
    return 99;
  }

  final sorted = [...anomalies]
    ..sort((a, b) {
      final g = groupIndexOf(a).compareTo(groupIndexOf(b));
      if (g != 0) return g;
      return (a.severity == AnomalySeverity.red ? 0 : 1).compareTo(
        b.severity == AnomalySeverity.red ? 0 : 1,
      );
    });

  final lines = <String>['Mohon dilengkapi / diperbaiki:'];
  if (sorted.isNotEmpty) {
    lines.addAll(['', 'ANOMALI']);
    for (var i = 0; i < sorted.length; i++) {
      final a = sorted[i];
      final labels = anomalyFieldLabels(a, fields);
      final where = labels.isEmpty ? '' : ' ($labels)';
      lines.add('${i + 1}. ${a.title}$where: ${a.description}');
    }
  }

  final missing = report?.missing ?? const <RequiredField>[];
  if (missing.isNotEmpty) {
    lines.addAll(['', 'KOLOM KOSONG (${missing.length})']);
    final byGroup = <String, List<String>>{};
    for (final f in missing) {
      byGroup.putIfAbsent(f.group, () => []).add(f.label);
    }
    for (final entry in byGroup.entries) {
      lines.add('- ${plainGroupTitle(entry.key)}: ${entry.value.join(', ')}');
    }
    lines.addAll(['', findingsFillHint]);
  }
  return lines.join('\n');
}

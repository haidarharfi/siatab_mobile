/// Penerjemah nama field backend menjadi label dan tab form yang dikenali
/// pengguna. Dipakai untuk pesan validasi server agar tidak menampilkan
/// key teknis seperti `keterangan_operasi`.
class OperatorFieldDescription {
  const OperatorFieldDescription({required this.label, this.tab});

  final String label;
  final String? tab;
}

const _tabsByModel = <String, List<String>>{
  'sumur': ['Info Dasar', 'Manfaat', 'Teknis', 'Kondisi', 'Lainnya'],
  'mataAir': ['Info Dasar', 'Manfaat', 'Teknis', 'Kondisi', 'Lainnya'],
  'sungai': ['Info Dasar', 'Manfaat', 'Teknis', 'Kondisi', 'Lainnya'],
  'penampunganAirHujan': [
    'Info Dasar',
    'Curah Hujan',
    'Teknis',
    'Kondisi',
    'Lainnya',
  ],
  'embung': ['Info Dasar', 'Teknis', 'Manfaat', 'Konstruksi'],
};

const _pathLabels = <String, String>{
  'detail.teknis.jenis_sumur': 'Jenis Sumur',
  'detail.teknis.jenis_pipa': 'Jenis Pipa',
  'detail.teknis.pompa.jenis': 'Jenis Pompa',
  'detail.teknis.pompa.head': 'Head Pompa',
  'detail.info_lain.screen.posisi': 'Posisi Screen',
  'detail.info_lain.screen.panjang': 'Panjang Screen',
  'detail.info_lain.screen.jenis': 'Jenis Screen',
  'detail.teknis.sumber_penggerak.biaya_operasional':
      'Biaya Operasional Sumber Penggerak',
  'detail.teknis.aset.status_tanah': 'Status Tanah',
  'detail.teknis.aset.luas_bangunan': 'Luas Bangunan',
  'detail.teknis.jaringan_air_baku.panjang': 'Panjang Jaringan Air Baku',
  'detail.teknis.jaringan_air_baku.reservoar': 'Reservoar Jaringan Air Baku',
  'detail.teknis.jaringan_air_baku.hidran_umum': 'Jumlah Hidran Umum',
  'detail.teknis.jaringan_irigasi.panjang': 'Panjang Jaringan Irigasi',
  'detail.teknis.jaringan_irigasi.sistem_jaringan': 'Sistem Jaringan Irigasi',
  'detail.teknis.jaringan_irigasi.jml_box_bagi':
      'Jumlah Box Bagi Jaringan Irigasi',
  'detail.teknis.jaringan_irigasi.jml_sprinkler':
      'Jumlah Sprinkler Jaringan Irigasi',
  'detail.teknis.kelembagaan.nama': 'Nama Kelembagaan',
  'detail.teknis.kelembagaan.legalitas': 'Legalitas Kelembagaan',
  'detail.teknis.kelembagaan.tahun_berdiri': 'Tahun Berdiri Kelembagaan',
  'detail.teknis.kelembagaan.no_kontak': 'Nomor Kontak Kelembagaan',
  'detail.teknis.luas_dta': 'Luas DTA',
  'detail.teknis.kapasitas_tampungan': 'Kapasitas Tampungan',
  'detail.teknis.tahun_rehabilitasi': 'Tahun Rehabilitasi',
  'detail.teknis.status_serah_terima_kelola': 'Status Serah Terima Kelola',
  'detail.teknis.debit.yang_dimanfaatkan': 'Debit yang Dimanfaatkan',
  'detail.teknis.debit.pengukuran_sesaat': 'Debit Pengukuran Sesaat',
  'detail.teknis.debit.musim_kemarau': 'Debit Musim Kemarau',
  'detail.teknis.debit.musim_hujan': 'Debit Musim Hujan',
  'detail.manfaat.irigasi.luas_di.awal': 'Luas DI Irigasi Awal',
  'detail.manfaat.irigasi.luas_di.saat_ini': 'Luas DI Irigasi Saat Ini',
  'detail.manfaat.irigasi.suplesi.awal': 'Suplesi Irigasi Awal',
  'detail.manfaat.irigasi.suplesi.saat_ini': 'Suplesi Irigasi Saat Ini',
  'detail.info_lain.parameter_kualitas_air.baku_mutu': 'Baku Mutu Kualitas Air',
  'detail.info_lain.parameter_kualitas_air.ph': 'pH Kualitas Air',
  'detail.info_lain.parameter_kualitas_air.temperatur':
      'Temperatur Kualitas Air',
  'detail.info_lain.parameter_kualitas_air.tds': 'TDS Kualitas Air',
  'detail.info_lain.parameter_hidraulik.konduktivitas':
      'Konduktivitas Hidraulik',
  'detail.info_lain.parameter_hidraulik.storativitas': 'Storativitas Hidraulik',
  'detail.info_lain.parameter_hidraulik.transmisivitas':
      'Transmisivitas Hidraulik',
  'detail.info_lain.parameter_muka_air.swl': 'SWL Muka Air',
  'detail.info_lain.parameter_muka_air.dwl': 'DWL Muka Air',
  'detail.info_lain.instansi_pembangunan': 'Instansi Pembangunan',
  'detail.info_lain.status_pendanaan': 'Status Pendanaan',
  'detail.info_lain.litologi': 'Litologi',
};

const _leafLabels = <String, String>{
  'fungsi_sumur': 'Fungsi Sumur',
  'status_pekerjaan': 'Status Pekerjaan',
  'status_operasi': 'Status Operasi',
  'keterangan_operasi': 'Keterangan Operasi',
  'tagging_project': 'Tagging Project',
  'kewenangan': 'Kewenangan',
  'lintas_kewenangan': 'Lintas Kewenangan',
  'no_perpres': 'Nomor Perpres',
  'nomor_perpres': 'Nomor Perpres',
  'nama_cat': 'Nama CAT',
  'nama_ws': 'Nama WS',
  'nama_das': 'Nama DAS',
  'nama_balai': 'Nama Balai',
  'balai_id': 'Nama Balai',
  'ws_id': 'Nama WS',
  'das_id': 'Nama DAS',
  'nama_sumur': 'Nama Sumur',
  'kode_sumur': 'Kode Sumur',
  'kode_integrasi': 'Kode Integrasi',
  'kode_integrasi_monev': 'Kode Integrasi Monev',
  'kode_bmn': 'Kode BMN',
  'op_oleh': 'Dioperasikan Oleh',
  'sumber_daya_pompa': 'Sumber Daya Pompa',
  'index_pertanaman': 'Index Pertanaman',
  'tahun_mulai_pembangunan': 'Tahun Mulai Pembangunan',
  'tahun_selesai_pembangunan': 'Tahun Selesai Pembangunan',
  'manfaat_jiwa': 'Manfaat Jiwa',
  'manfaat_debit': 'Debit Manfaat',
  'manfaat_luas_di_awal': 'Luas DI Awal',
  'manfaat_luas_di_saat_ini': 'Luas DI Saat Ini',
  'salinitas': 'Salinitas',
  'jenis_monitoring': 'Jenis Monitoring',
  'nama_sistem': 'Nama Sistem',
  'nama_mata_air': 'Nama Mata Air',
  'nama_sungai': 'Nama Sungai',
  'nama_objek': 'Nama Objek Infrastruktur',
  'nama_infrastruktur': 'Nama Infrastruktur',
  'kelompok_data': 'Kelompok Data Dasar',
  'jenis_sistem': 'Jenis Sistem',
  'jenis_intake': 'Jenis Intake',
  'jenis_spam': 'Jenis SPAM',
  'sumber_air': 'Sumber Air Baku',
  'teknis_sistem_pengambilan_air': 'Sistem Pengambilan Air',
  'dl_bk_prov_id': 'Provinsi Daerah Layanan BK',
  'dl_bk_kota_id': 'Kota/Kabupaten Daerah Layanan BK',
  'dl_bk_kec_id': 'Kecamatan Daerah Layanan BK',
  'dl_bk_kel_id': 'Kelurahan/Desa Daerah Layanan BK',
  'dl_jiat_prov_id': 'Provinsi Daerah Layanan JIAT',
  'dl_jiat_kota_id': 'Kota/Kabupaten Daerah Layanan JIAT',
  'dl_jiat_kec_id': 'Kecamatan Daerah Layanan JIAT',
  'dl_jiat_kel_id': 'Kelurahan/Desa Daerah Layanan JIAT',
};

const _acronyms = <String, String>{
  'cat': 'CAT',
  'ws': 'WS',
  'das': 'DAS',
  'bmn': 'BMN',
  'pah': 'PAH',
  'spam': 'SPAM',
  'jiat': 'JIAT',
  'bk': 'BK',
  'dta': 'DTA',
  'di': 'DI',
  'ph': 'pH',
  'tds': 'TDS',
  'swl': 'SWL',
  'dwl': 'DWL',
  'jml': 'Jumlah',
  'prov': 'Provinsi',
  'kec': 'Kecamatan',
  'kel': 'Kelurahan/Desa',
  'no': 'Nomor',
};

const _firstTabKeys = <String>{
  'fungsi_sumur',
  'status_pekerjaan',
  'status_operasi',
  'keterangan_operasi',
  'tagging_project',
  'kewenangan',
  'lintas_kewenangan',
  'no_perpres',
  'nomor_perpres',
  'nama_cat',
  'nama_ws',
  'nama_das',
  'nama_balai',
  'balai_id',
  'ws_id',
  'das_id',
  'nama_sumur',
  'kode_sumur',
  'kode_integrasi',
  'kode_integrasi_monev',
  'nama_sistem',
  'nama_mata_air',
  'nama_sungai',
  'nama_objek',
  'nama_infrastruktur',
  'kelompok_data',
  'jenis_sistem',
  'jenis_intake',
  'jenis_spam',
  'sumber_air',
  'jenis_sumur',
  'jenis_pipa',
  'lat',
  'lng',
  'latitude',
  'longitude',
  'elevasi',
  'provinsi',
  'kota',
  'kecamatan',
  'kelurahan',
  'provinsi_id',
  'kota_id',
  'kecamatan_id',
  'kelurahan_id',
};

const _lastTabKeys = <String>{
  'kode_bmn',
  'op_oleh',
  'salinitas',
  'jenis_monitoring',
  'instansi_pembangunan',
  'status_pendanaan',
  'litologi',
  'status_serah_terima_kelola',
};

const _genericLeaves = <String>{
  'jenis',
  'panjang',
  'kondisi',
  'nama',
  'head',
  'reservoar',
  'hidran_umum',
};

const _fieldPrefixes = <String>[
  'detail',
  'keterangan',
  'status',
  'nama',
  'kode',
  'fungsi',
  'tagging',
  'no',
  'nomor',
  'kewenangan',
  'lintas',
  'manfaat',
  'tahun',
  'jenis',
  'sumber',
  'salinitas',
  'index',
  'op',
  'provinsi',
  'kota',
  'kecamatan',
  'kelurahan',
  'dl',
  'balai',
  'ws',
  'das',
  'teknis',
  'lokasi',
];

const _modelTokens = <String>{
  'sumur',
  'embung',
  'sungai',
  'mata_air',
  'penampungan_air_hujan',
  'data_sumur',
  'data_embung',
};

final _requiredPattern = RegExp(
  r'harap\s+di\s*isi|wajib\s+di\s*isi|harus\s+di\s*isi|tidak\s+boleh\s+kosong|required',
  caseSensitive: false,
);

final _tokenPattern = RegExp(r'[a-z][a-z0-9_]*(?:\.[a-z0-9_]+)*');

OperatorFieldDescription describeOperatorField(String? model, String rawKey) {
  final parts = rawKey
      .split('.')
      .where((part) => part.isNotEmpty)
      .toList(growable: false);
  final leaf = parts.isEmpty ? rawKey : parts.last;
  return OperatorFieldDescription(
    label: _labelFor(parts),
    tab: _tabFor(model, parts, leaf),
  );
}

String _labelFor(List<String> parts) {
  if (parts.isEmpty) return '';
  final path = parts.join('.');
  final exact = _pathLabels[path] ?? _leafLabels[path];
  if (exact != null) return exact;
  final leaf = parts.last;
  final leafLabel = _leafLabels[leaf] ?? _humanize(leaf);
  if (parts.length >= 2 && _genericLeaves.contains(leaf)) {
    final parent = _humanize(parts[parts.length - 2]);
    if (parent.isNotEmpty && parent.toLowerCase() != leafLabel.toLowerCase()) {
      return '$leafLabel $parent';
    }
  }
  return leafLabel;
}

String _humanize(String raw) {
  final cleaned = raw.endsWith('_id') ? raw.substring(0, raw.length - 3) : raw;
  final words = cleaned.split('_').where((word) => word.isNotEmpty).toList();
  if (words.isEmpty) return raw;
  final mapped = [for (final word in words) _acronyms[word] ?? word].join(' ');
  final first = mapped[0].toUpperCase();
  final rest = mapped.substring(1);
  return '$first$rest';
}

String? _tabFor(String? model, List<String> parts, String leaf) {
  final tabs = _tabsByModel[model];
  final path = parts.join('.');

  if (parts.length >= 2 && parts.first == 'detail') {
    switch (parts[1]) {
      case 'kondisi':
        return 'Kondisi';
      case 'manfaat':
        return 'Manfaat';
      case 'konstruksi':
        return 'Konstruksi';
      case 'curah_hujan':
        return 'Curah Hujan';
      case 'teknis':
        if (path == 'detail.teknis.jenis_sumur' && model == 'sumur') {
          return 'Info Dasar';
        }
        return 'Teknis';
      case 'info_lain':
        return tabs != null && tabs.contains('Lainnya') ? 'Lainnya' : null;
    }
  }

  if (_firstTabKeys.contains(path) || _firstTabKeys.contains(leaf)) {
    return 'Info Dasar';
  }
  if (leaf.startsWith('manfaat_')) return 'Manfaat';
  if (_lastTabKeys.contains(path) || _lastTabKeys.contains(leaf)) {
    return tabs != null && tabs.contains('Lainnya') ? 'Lainnya' : null;
  }
  if (leaf.startsWith('tahun_') ||
      leaf.startsWith('teknis_') ||
      leaf.startsWith('sumber_daya')) {
    return 'Teknis';
  }
  return null;
}

bool _looksLikeFieldToken(String token) {
  if (token == 'detail') return false;
  if (_modelTokens.contains(token)) return false;
  if (!token.contains('_') && !token.contains('.')) return false;
  final leaf = token.split('.').last;
  if (token.startsWith('data_') || token.contains('tidak_')) {
    return false;
  }
  if (_pathLabels.containsKey(token) ||
      _leafLabels.containsKey(token) ||
      _leafLabels.containsKey(leaf)) {
    return true;
  }
  return _fieldPrefixes.any(
    (prefix) => leaf == prefix || leaf.startsWith('${prefix}_'),
  );
}

/// Ubah pesan error server (map `errors` atau string bebas) menjadi kalimat
/// yang menyebut tab dan nama field yang bisa dipahami pengguna.
String friendlyOperatorErrorMessage(
  String? model,
  String rawMessage, {
  Map<String, List<String>> fieldErrors = const {},
}) {
  if (fieldErrors.isNotEmpty) {
    final lines = <String>[];
    fieldErrors.forEach((field, messages) {
      lines.add(_fieldIssueLine(model, field, messages));
    });
    final shown = lines.take(5).join('\n');
    final more = lines.length > 5 ? '\n(+${lines.length - 5} lainnya)' : '';
    return 'Periksa kembali isian berikut:\n$shown$more';
  }

  final normalized = rawMessage.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (normalized.isEmpty) {
    return 'Data belum lengkap atau belum valid. '
        'Periksa kembali isian bertanda * lalu kirim ulang.';
  }

  final tokens = <String>{};
  for (final match in _tokenPattern.allMatches(normalized)) {
    final token = match.group(0)!;
    if (_looksLikeFieldToken(token)) tokens.add(token);
  }

  if (tokens.isNotEmpty) {
    final lines = [
      for (final token in tokens) _fieldIssueLine(model, token, [normalized]),
    ];
    return 'Periksa kembali isian berikut:\n${lines.join('\n')}';
  }

  if (_requiredPattern.hasMatch(normalized)) {
    return 'Ada isian wajib yang belum diisi. '
        'Periksa kembali isian bertanda * lalu kirim ulang.';
  }

  return 'Data belum lengkap atau belum valid. '
      'Periksa kembali isian bertanda * lalu kirim ulang.';
}

String _fieldIssueLine(String? model, String field, List<String> messages) {
  final info = describeOperatorField(model, field);
  final location = info.tab == null ? '' : 'Tab "${info.tab}" — ';
  final raw = messages
      .map((message) => message.trim())
      .where((message) => message.isNotEmpty)
      .join(' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  if (raw.isEmpty || _requiredPattern.hasMatch(raw)) {
    return '• $location${info.label} wajib diisi.';
  }

  var cleaned = raw;
  for (final part in field.split('.')) {
    cleaned = cleaned.replaceAll(RegExp('\\b$part\\b'), info.label);
  }
  cleaned = cleaned
      .replaceAll(
        RegExp(r'bagian\s+tidak\s+terdeteksi\s*>?\s*', caseSensitive: false),
        '',
      )
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return '• $location${info.label}: $cleaned';
}

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:siatab_mobile/data/infrastructure_submit_service.dart';
import 'package:siatab_mobile/features/operator/embung/embung_form_provider.dart';
import 'package:siatab_mobile/features/operator/intake_sungai/intake_form_provider.dart';
import 'package:siatab_mobile/features/operator/mata_air/mata_air_form_provider.dart';
import 'package:siatab_mobile/features/operator/pah/pah_form_provider.dart';
import 'package:siatab_mobile/features/operator/shared/web_options.dart';
import 'package:siatab_mobile/features/operator/sumur/sumur_form_provider.dart';

/// Field `required` di SumurValidateRequest / MataAirValidateRequest /
/// EmbungValidateRequest (siatab-backend-dev). Kalau backend menambah field
/// wajib, tambahkan di sini supaya test menangkap field yang belum dikirim.
const _sumurRequired = [
  'fungsi_sumur',
  'status_pekerjaan',
  'keterangan_operasi',
  'tagging_project',
  'kewenangan',
  'no_perpres',
  'nama_cat',
  'das_id',
  'debit_awal',
  'debit_konservasi',
  'detail.teknis.jenis_sumur',
  'detail.teknis.jenis_pipa',
  'detail.info_lain.screen.posisi',
  'detail.info_lain.screen.panjang',
  'detail.info_lain.screen.jenis',
  'tahun_selesai_pembangunan',
  'tahun_mulai_pembangunan',
  'index_pertanaman',
  'detail.teknis.pompa.jenis',
  'detail.teknis.pompa.head',
  'sumber_daya_pompa',
  'detail.teknis.sumber_penggerak.biaya_operasional',
  'detail.teknis.aset.status_tanah',
  'detail.teknis.aset.luas_bangunan',
  'detail.teknis.jaringan_air_baku.panjang',
  'detail.teknis.jaringan_air_baku.reservoar',
  'detail.teknis.jaringan_air_baku.hidran_umum',
  'detail.teknis.jaringan_irigasi.panjang',
  'detail.teknis.jaringan_irigasi.jml_box_bagi',
  'detail.teknis.jaringan_irigasi.jml_sprinkler',
  'detail.kondisi.sumur.kondisi',
  'detail.kondisi.reservoir.kondisi',
  'detail.kondisi.pompa.kondisi',
  'detail.kondisi.rumah_pompa.kondisi',
  'detail.kondisi.air_baku.hidran_umum.kondisi',
  'detail.kondisi.air_baku.pipa_saluran.kondisi',
  'detail.kondisi.air_tanah.pipa_saluran.kondisi',
  'detail.kondisi.air_tanah.box_pembagi.kondisi',
  'detail.kondisi.air_tanah.sprinkler.kondisi',
  'detail.kondisi.penggerak.kondisi',
  'detail.teknis.kelembagaan.nama',
  'detail.info_lain.parameter_kualitas_air.baku_mutu',
  'detail.info_lain.parameter_kualitas_air.ph',
  'detail.info_lain.parameter_kualitas_air.temperatur',
  'detail.info_lain.parameter_kualitas_air.tds',
  'salinitas',
  'detail.info_lain.parameter_hidraulik.konduktivitas',
  'detail.info_lain.parameter_hidraulik.storativitas',
  'detail.info_lain.parameter_hidraulik.transmisivitas',
  'detail.info_lain.parameter_muka_air.swl',
  'detail.info_lain.parameter_muka_air.dwl',
  'detail.info_lain.instansi_pembangunan',
  'detail.info_lain.status_pendanaan',
  'kode_bmn',
  'op_oleh',
  'detail.teknis.status_serah_terima_kelola',
  'manfaat_jiwa',
  'manfaat_luas_di_awal',
  'manfaat_luas_di_saat_ini',
  'jenis_monitoring',
];

const _mataAirRequired = [
  'nama_sistem',
  'nama_cat',
  'status_pekerjaan',
  'keterangan_operasi',
  'tagging_project',
  'no_perpres',
  'jenis_sistem',
  'das_id',
  'kewenangan',
  'lintas_kewenangan',
  'manfaat_jiwa',
  'manfaat_debit',
  'dl_bk_prov_id',
  'dl_bk_kota_id',
  'dl_bk_kec_id',
  'dl_bk_kel_id',
  'detail.manfaat.irigasi.luas_di.awal',
  'detail.manfaat.irigasi.luas_di.saat_ini',
  'detail.manfaat.irigasi.suplesi.awal',
  'detail.manfaat.irigasi.suplesi.saat_ini',
  'dl_jiat_prov_id',
  'dl_jiat_kota_id',
  'dl_jiat_kec_id',
  'dl_jiat_kel_id',
  'detail.teknis.luas_dta',
  'detail.teknis.kapasitas_tampungan',
  'teknis_sistem_pengambilan_air',
  'tahun_mulai_pembangunan',
  'tahun_selesai_pembangunan',
  'detail.teknis.tahun_rehabilitasi',
  'detail.teknis.status_serah_terima_kelola',
  'detail.teknis.aset.status_tanah',
  'detail.teknis.aset.luas_bangunan',
  'detail.teknis.pompa.jenis',
  'detail.teknis.pompa.head',
  'detail.teknis.debit.yang_dimanfaatkan',
  'detail.teknis.debit.pengukuran_sesaat',
  'detail.teknis.debit.musim_kemarau',
  'detail.teknis.debit.musim_hujan',
  'detail.teknis.jaringan_air_baku.panjang',
  'detail.teknis.jaringan_air_baku.reservoar',
  'detail.teknis.jaringan_air_baku.hidran_umum',
  'detail.teknis.jaringan_irigasi.panjang',
  'detail.teknis.jaringan_irigasi.sistem_jaringan',
  'detail.teknis.jaringan_irigasi.jml_box_bagi',
  'detail.teknis.jaringan_irigasi.jml_sprinkler',
  'detail.teknis.kelembagaan.nama',
  'detail.teknis.kelembagaan.legalitas',
  'detail.teknis.kelembagaan.tahun_berdiri',
  'detail.teknis.kelembagaan.no_kontak',
  'detail.kondisi.broncaptering.kondisi',
  'detail.kondisi.reservoir.kondisi',
  'detail.kondisi.pompa.kondisi',
  'detail.kondisi.rumah_pompa.kondisi',
  'detail.kondisi.hidran_umum.kondisi',
  'detail.kondisi.pipa_saluran_air_baku.kondisi',
  'detail.kondisi.pipa_saluran_air_tanah.kondisi',
  'detail.kondisi.box_pembagi.kondisi',
  'detail.kondisi.sprinkler.kondisi',
  'detail.kondisi.penggerak.kondisi',
  'detail.info_lain.litologi',
  'detail.info_lain.instansi_pembangunan',
  'detail.info_lain.status_pendanaan',
  'kode_bmn',
  'op_oleh',
  'detail.info_lain.parameter_kualitas_air.baku_mutu',
  'detail.info_lain.parameter_kualitas_air.ph',
  'detail.info_lain.parameter_kualitas_air.temperatur',
  'detail.info_lain.parameter_kualitas_air.tds',
];

/// Apakah [path] bertitik ada di [fields] (nilai boleh null: yang dicek
/// pemetaan key-nya, bukan isian user).
bool _hasPath(Map<String, Object?> fields, String path) {
  Object? node = fields;
  for (final part in path.split('.')) {
    if (node is! Map || !node.containsKey(part)) return false;
    node = node[part];
  }
  return true;
}

List<String> _missing(Map<String, Object?> fields, List<String> required) => [
  for (final path in required)
    if (!_hasPath(fields, path)) path,
];

void main() {
  group('InfrastructureSubmitService.encodeFields', () {
    test('skips empty values and JSON-encodes groups like the website', () {
      final encoded = InfrastructureSubmitService.encodeFields({
        'nama': '  Embung A ',
        'kosong': '',
        'null': null,
        'aktif': true,
        'angka': 12,
        'detail': {
          'teknis': {'a': '1', 'b': null, 'c': ''},
          'kosong': {'x': null},
        },
        'daftar': ['IKN'],
      });

      expect(encoded['nama'], 'Embung A');
      expect(encoded.containsKey('kosong'), isFalse);
      expect(encoded.containsKey('null'), isFalse);
      expect(encoded['aktif'], '1');
      expect(encoded['angka'], '12');
      expect(jsonDecode(encoded['detail']!), {
        'teknis': {'a': '1'},
      });
      expect(jsonDecode(encoded['daftar']!), ['IKN']);
    });
  });

  group('InfrastructureSubmitService.parseResponse', () {
    test('success returns new id', () {
      final result = InfrastructureSubmitService.parseResponse(
        200,
        jsonEncode({
          'success': true,
          'data': {'id': 77},
        }),
      );
      expect(result.success, isTrue);
      expect(result.id, 77);
    });

    test('422 shows server validation messages with field and tab', () {
      final result = InfrastructureSubmitService.parseResponse(
        422,
        jsonEncode({
          'message': 'The given data was invalid.',
          'errors': {
            'nama_cat': ['Kolom Nama CAT Harap Diisi'],
          },
        }),
        model: 'sumur',
      );
      expect(result.success, isFalse);
      expect(result.message, contains('Tab "Info Dasar"'));
      expect(result.message, contains('Nama CAT wajib diisi.'));
      expect(result.message, isNot(contains('Kolom Nama CAT')));
      expect(result.fieldErrors.keys, contains('nama_cat'));
    });

    test('raw server validation message is translated to a friendly field', () {
      final result = InfrastructureSubmitService.parseResponse(
        400,
        jsonEncode({
          'message':
              'Data sumur tidak valid. Bagian tidak terdeteksi > '
              'keterangan_operasi: Kolom operasi harap diisi.',
        }),
        model: 'sumur',
      );
      expect(result.success, isFalse);
      expect(result.message, contains('Periksa kembali isian berikut'));
      expect(result.message, contains('Tab "Info Dasar"'));
      expect(result.message, contains('Keterangan Operasi wajib diisi.'));
      expect(result.message, isNot(contains('keterangan_operasi')));
      expect(result.message, isNot(contains('tidak terdeteksi')));
    });

    test('422 nested field names mention the correct tab and label', () {
      final result = InfrastructureSubmitService.parseResponse(
        422,
        jsonEncode({
          'errors': {
            'detail.teknis.jenis_pipa': ['Kolom ini wajib diisi'],
            'detail.kondisi.sumur.kondisi': ['Kolom ini wajib diisi'],
          },
        }),
        model: 'sumur',
      );
      expect(result.message, contains('Tab "Teknis" — Jenis Pipa'));
      expect(result.message, contains('Tab "Kondisi" — Kondisi Sumur'));
      expect(result.message, isNot(contains('detail.')));
    });

    test('403 explains missing permission', () {
      final result = InfrastructureSubmitService.parseResponse(403, '{}');
      expect(result.success, isFalse);
      expect(result.message, contains('izin'));
    });
  });

  group('SubmitFormat', () {
    test('formats dates like the website date boxes', () {
      final date = DateTime(2024, 3, 7);
      expect(SubmitFormat.ymdSlash(date), '2024/03/07');
      expect(SubmitFormat.dmyDash(date), '07-03-2024');
    });

    test('normalizes decimal comma', () {
      expect(SubmitFormat.number('12,5'), '12.5');
      expect(SubmitFormat.number(' '), isNull);
    });
  });

  group('Payload covers every field the server requires', () {
    test('Sumur', () {
      final form = SumurFormProvider();
      expect(_missing(form.buildFields(), _sumurRequired), isEmpty);
      form.dispose();
    });

    test('Mata Air', () {
      final form = MataAirFormProvider();
      expect(_missing(form.buildFields(), _mataAirRequired), isEmpty);
      form.dispose();
    });

    test('Embung', () {
      final form = EmbungFormProvider();
      expect(_missing(form.buildFields(), ['nama_infrastruktur']), isEmpty);
      form.dispose();
    });
  });

  group('Payload values', () {
    test('Embung maps nested groups and benefit lists', () {
      final form = EmbungFormProvider()
        ..namaInfrastruktur.text = 'Embung Uji'
        ..tipeEmbung = 'Urugan'
        ..jenisPintu = 'Irigasi'
        ..taggingProject = 'Major Project'
        ..tglMulaiOperasi = DateTime(2023, 1, 2);
      form.tambahManfaat(form.irigasiBaku, 'DI Uji', '12', 'Ha');

      final fields = form.buildFields(balaiId: 5);
      expect(fields['nama_infrastruktur'], 'Embung Uji');
      expect(fields['balai_id'], 5);
      expect(fields['tanggal_mulai_beroperasi'], '02-01-2023');
      expect(fields['data_tagging'], ['Major Project']);
      final teknis = fields['data_teknis']! as Map;
      expect(teknis['type'], 'Urugan');
      final outlet = (fields['data_inlet_outlet']! as Map)['outlet'] as Map;
      expect(outlet['jenis_pintu'], ['Irigasi']);
      final manfaat = fields['data_manfaat']! as Map;
      expect(manfaat['irigasi_baku'], [
        {'nama_daerah_irigasi': 'DI Uji', 'luas_daerah_irigasi': '12'},
      ]);
      form.dispose();
    });

    test('Sumur nests kondisi keys with dots (air_baku.hidran_umum)', () {
      final form = SumurFormProvider()
        ..kondisi['Hidran Umum'] = 'Tidak Ada'
        ..kondisi['Sumur'] = 'Baik'
        ..jenisMonitoring = 'AWLR';
      final fields = form.buildFields();
      final kondisi = (fields['detail']! as Map)['kondisi'] as Map;
      expect((kondisi['air_baku'] as Map)['hidran_umum'], {
        'kondisi': 'Tidak Ada',
        'keterangan': '',
      });
      expect((kondisi['sumur'] as Map)['kondisi'], 'Baik');
      expect(fields['jenis_monitoring'], ['AWLR']);
      form.dispose();
    });

    test('PAH and Intake send region ids under website field names', () {
      final pah = PahFormProvider();
      final pahFields = pah.buildFields();
      for (final key in [
        'provinsi_id',
        'kota_id',
        'kecamatan_id',
        'kelurahan_id',
        'balai_id',
        'ws_id',
        'das_id',
      ]) {
        expect(pahFields.containsKey(key), isTrue, reason: key);
      }
      pah.dispose();

      final intake = IntakeFormProvider();
      final intakeFields = intake.buildFields();
      for (final key in [
        'dl_prov_id',
        'dl_kota_id',
        'dl_kec_id',
        'dl_kel_id',
      ]) {
        expect(intakeFields.containsKey(key), isTrue, reason: key);
      }
      intake.dispose();
    });
  });

  test('Kondisi labels match the provider component lists', () {
    expect(
      SumurFormProvider.kondisiServer.keys.toSet(),
      SumurOptions.kondisiItems.toSet(),
    );
    expect(
      MataAirFormProvider.kondisiServer.keys.toSet(),
      MataAirOptions.kondisiItems.toSet(),
    );
    expect(
      PahFormProvider.kondisiServer.keys.toSet(),
      PahOptions.kondisiItems.toSet(),
    );
    expect(WebOptions.kondisiAtauTidakAda, contains('Tidak Ada'));
  });

  test('Every document category maps to a server file category', () {
    expect(
      SumurFormProvider.fileKategoriServer.keys.toSet(),
      SumurOptions.docKategori.toSet(),
    );
    expect(
      EmbungFormProvider.fileKategoriServer.keys.toSet(),
      EmbungFormProvider.embungDocKategori.toSet(),
    );
  });
}

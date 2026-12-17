import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siatab_mobile/data/auth_service.dart';
import 'package:siatab_mobile/data/public_map_token_service.dart';
import 'package:siatab_mobile/data/verification_service.dart';
import 'package:siatab_mobile/models/infra_quality.dart';
import 'package:siatab_mobile/models/verification_chat.dart';
import 'package:siatab_mobile/models/water_asset.dart';

/// Login tiruan lewat sesi tersimpan (tanpa jaringan).
Future<AuthService> _authWith({
  List<String> roles = const [],
  List<String> abilities = const [],
  String? balai,
  List<String> balais = const [],
}) async {
  SharedPreferences.setMockInitialValues({
    'siatab_access_token': 'tok',
    'siatab_token_expiry': DateTime.now()
        .add(const Duration(days: 1))
        .toIso8601String(),
    'siatab_session': jsonEncode({
      'role': 'admin',
      'name': 'Uji',
      'balai_nama': balai,
      'balais': balais,
      'role_names': roles,
      'abilities': abilities,
    }),
  });
  final auth = AuthService();
  await auth.restoreSession();
  return auth;
}

void main() {
  group('Percakapan verifikasi (sama dengan verificationChat.js)', () {
    test('id pesan memakai hash yang sama dengan website', () {
      final m = normalizeChatMessage({
        'role': 'operator',
        'text': 'Halo',
        'timestamp': '01/02/2026',
      });
      expect(m.id, 'msg_973666302_0');

      final withAttachment = normalizeChatMessage({
        'role': 'verifikator',
        'text': 'Cek foto',
        'timestamp': '16/12/2026',
        'attachments': [
          {'url': 'https://x/a.jpg'},
        ],
      }, index: 2);
      expect(withAttachment.id, 'msg_337138464_2');
    });

    test('format lama teks biasa tetap terbaca', () {
      final list = parseVerificationChat(
        '[verifikator|01/01/2026] Mohon cek\n\n'
        'operator: Sudah diperbaiki\n\n'
        'Koordinat salah',
      );
      expect(list.map((m) => m.role), [
        'verifikator',
        'operator',
        'verifikator',
      ]);
      expect(list[0].timestamp, '01/01/2026');
      expect(list[1].text, 'Sudah diperbaiki');
      // Id dihitung dengan hash JS (diverifikasi terpisah dengan simulasi
      // aritmetika int32 JavaScript).
      expect(list[2].id, 'msg_2040185800_2');
    });

    test('serialisasi mempertahankan pesan lama apa adanya', () {
      const note =
          '[{"id":"abc","role":"operator","kind":"message","timestamp":"01/01/2026","text":"Sudah","attachments":[]}]';
      final messages = parseVerificationChat(note);
      final out = serializeVerificationChat([
        ...messages,
        newVerifierMessage('Terima kasih', now: DateTime(2026, 12, 16)),
      ]);
      final decoded = jsonDecode(out) as List;
      expect(decoded.first, jsonDecode(note).first);
      expect(decoded.last['role'], 'verifikator');
      expect(decoded.last['timestamp'], '16/12/2026');
      expect(decoded.last['id'], startsWith('msg_'));
      expect(decoded.last['id'], endsWith('_1'));
    });

    test('pesan kosong dibuang, separator dipertahankan', () {
      final out =
          jsonDecode(
                serializeVerificationChat([
                  {'role': 'verifikator', 'text': '   '},
                  {'role': 'system', 'kind': 'separator', 'text': 'x'},
                ]),
              )
              as List;
      expect(out, hasLength(1));
      expect(out.single['kind'], 'separator');
    });

    test('menutup percakapan hanya sekali', () {
      final messages = parseVerificationChat(
        serializeVerificationChat([newVerifierMessage('ok')]),
      );
      final closed = parseVerificationChat(
        serializeVerificationChat(closeVerificationChat(messages)),
      );
      expect(isVerificationChatClosed(closed), isTrue);
      expect(closed.last.text, verificationChatEndText);
      expect(closeVerificationChat(closed), hasLength(closed.length));
    });

    test('hak ubah pesan: verifikator hanya pesannya sendiri', () {
      final op = normalizeChatMessage({'role': 'operator', 'text': 'a'});
      final ver = normalizeChatMessage({'role': 'verifikator', 'text': 'b'});
      expect(
        canManageChatMessage(op, actorRole: 'verifikator', isSuperadmin: false),
        isFalse,
      );
      expect(
        canManageChatMessage(
          ver,
          actorRole: 'verifikator',
          isSuperadmin: false,
        ),
        isTrue,
      );
      expect(
        canManageChatMessage(op, actorRole: 'verifikator', isSuperadmin: true),
        isTrue,
      );
    });
  });

  group('Anomali (sama dengan infraQuality.js)', () {
    test('sumur operasi tapi pompa rusak berat', () {
      final list = detectAnomalies({
        'lat': '-6.9',
        'lng': '107.6',
        'status_operasi': 'Operasi',
        'detail': {
          'kondisi': {
            'sumur': {'kondisi': 'Baik'},
            'pompa': {'kondisi': 'Rusak Berat'},
          },
        },
      }, AssetCategory.sumur);
      expect(list.map((a) => a.id), ['operasi_rusak_berat']);
      expect(list.single.severity, AnomalySeverity.orange);
      expect(list.single.fields, [
        'status_operasi',
        'detail.kondisi.pompa.kondisi',
      ]);
    });

    test('koordinat tidak valid + status & kondisi kosong', () {
      final list = detectAnomalies({
        'lat': '-6,9',
        'lng': '107.6',
      }, AssetCategory.intakeSungai);
      expect(list.map((a) => a.id), [
        'koordinat_tidak_valid',
        'status_kondisi_kosong',
      ]);
      expect(list.every((a) => a.severity == AnomalySeverity.red), isTrue);
    });

    test(
      'embung: hilang dianggap rusak berat, koordinat latitude/longitude',
      () {
        final list = detectAnomalies({
          'latitude': -7.1,
          'longitude': 110.2,
          'status_operasi': 'Beroperasi',
          'status_infrastruktur': 'Hilang / Tidak Beroperasi',
        }, AssetCategory.embung);
        expect(list.map((a) => a.id), ['operasi_rusak_berat']);
      },
    );

    test('data bersih tanpa anomali', () {
      expect(
        detectAnomalies({
          'lat': 1.5,
          'lng': 100,
          'status_operasi': 'Tidak Aktif',
          'detail': {
            'kondisi': {
              'reservoar': {'kondisi': 'Rusak Ringan'},
            },
          },
        }, AssetCategory.pahAbsah),
        isEmpty,
      );
    });
  });

  group('Kelengkapan kolom wajib (mandatoryFields.js)', () {
    final items = [
      {
        'itemType': 'tabbed',
        'tabs': [
          {
            'title': 'Info Dasar',
            'items': [
              {
                'itemType': 'group',
                'items': [
                  {'dataField': 'kodefikasi', 'editorType': 'dxTextBox'},
                  {
                    'dataField': 'nama_objek',
                    'editorType': 'dxTextBox',
                    'label': {'text': 'Nama Objek *'},
                  },
                  {
                    'dataField': 'debit',
                    'editorType': 'dxTextBox',
                    'label': {'text': 'Debit (l/det)'},
                  },
                  {
                    'dataField': 'status_operasi',
                    'editorType': 'dxSelectBox',
                    'editorOptions': {
                      'items': ['Operasi', 'Tidak Operasi'],
                    },
                  },
                  {'dataField': 'balai_id', 'editorType': 'dxSelectBox'},
                  {'dataField': 'tgl_operasi', 'editorType': 'dxDateBox'},
                  {
                    'dataField': 'detail.kondisi.pompa.keterangan',
                    'editorType': 'dxTextBox',
                  },
                ],
              },
            ],
          },
        ],
      },
    ];

    test('kolom sistem/opsional dilewati, jenis kolom sesuai web', () {
      final fields = requiredFieldsFromForm(items);
      expect(fields.map((f) => f.key), [
        'nama_objek',
        'debit',
        'status_operasi',
        'balai_id',
      ]);
      expect(fields.map((f) => f.kind), ['text', 'number', 'select', 'master']);
      expect(fields.first.label, 'Nama Objek');
      expect(fields.first.group, 'Info Dasar');
    });

    test('persentase, "-"/"0", dan Aset Foto wajib', () {
      final report = computeCompleteness({
        'nama_objek': 'Intake A',
        'debit': '0',
        'status_operasi': '-',
        'balai_id': null,
        'grouped_files': {'aset_foto': []},
      }, requiredFieldsFromForm(items));
      expect(report.total, 5);
      expect(report.filled, 3);
      expect(report.placeholder, 2);
      expect(report.withData, 1);
      expect(report.percentage, 60);
      expect(report.tier, 'mid');
      expect(report.missing.map((f) => f.key), [
        'balai_id',
        'grouped_files.aset_foto',
      ]);
    });
  });

  group('Peran & izin verifikator', () {
    test('role VERIFIKATOR dikenali dan boleh verifikasi', () async {
      final auth = await _authWith(
        roles: ['VERIFIKATOR'],
        abilities: ['verify.sumur', 'sumur.approveDelete'],
      );
      expect(auth.role, UserRole.verifikator);
      expect(auth.isOperator, isFalse);
      expect(auth.canVerify, isTrue);
      expect(auth.canVerifyCategory(AssetCategory.sumur), isTrue);
      expect(auth.canVerifyCategory(AssetCategory.embung), isFalse);
      expect(auth.canApproveDelete(AssetCategory.sumur), isTrue);
      expect(auth.canApproveDelete(AssetCategory.mataAir), isFalse);
    });

    test('operator biasa tidak bisa verifikasi', () async {
      final auth = await _authWith(
        roles: ['OPERATOR BALAI'],
        abilities: ['sumur.store', 'sumur.update'],
        balai: 'BWS X',
      );
      expect(auth.role, UserRole.operator);
      expect(auth.canVerify, isFalse);
      expect(auth.canApproveAnyDelete, isFalse);
    });

    test('verifikator wilayah hanya melihat balai wilayahnya', () async {
      final auth = await _authWith(
        roles: ['VERIFIKATOR WILAYAH I'],
        abilities: ['verify.sumur'],
        balais: ['BBWS Citarum', 'BWS Sumatera I'],
      );
      expect(auth.role, UserRole.verifikator);
      expect(auth.isGlobalRole, isFalse);
      expect(auth.visibleBalaiKeys, {'bbws citarum', 'bws sumatera i'});
    });

    test('operator lama tanpa daftar balai memakai balai tunggalnya', () async {
      final auth = await _authWith(roles: ['OPERATOR'], balai: 'BWS X ');
      expect(auth.visibleBalaiKeys, {'bws x'});
    });

    test('superadmin & admin tidak disaring meski punya balai', () async {
      final auth = await _authWith(roles: ['admin'], balais: ['BBWS Citarum']);
      expect(auth.visibleBalaiKeys, isNull);
    });

    test('ringkasan hak akses verifikator wilayah', () async {
      final auth = await _authWith(
        roles: ['VERIFIKATOR WILAYAH 4'],
        abilities: ['verify.sumur', 'verify.mataAir', 'sumur.approveDelete'],
        balais: ['BWS Papua', 'BWS Sulawesi I', 'BWS Sulawesi II'],
      );
      expect(auth.wilayahLabel, '3 balai');
      expect(auth.verifiableCategories, [
        AssetCategory.sumur,
        AssetCategory.mataAir,
      ]);
      expect(auth.deleteApprovalCategories, [AssetCategory.sumur]);
    });

    test('ringkasan hak akses admin: nasional & semua kategori', () async {
      final auth = await _authWith(roles: ['SUPERADMIN']);
      expect(auth.wilayahLabel, 'Semua balai (nasional)');
      expect(auth.verifiableCategories, AssetCategory.values);
      expect(auth.deleteApprovalCategories, AssetCategory.values);
    });

    test('superadmin boleh semua', () async {
      final auth = await _authWith(roles: ['SUPERADMIN', 'VERIFIKATOR']);
      expect(auth.role, UserRole.admin);
      expect(auth.isSuperadmin, isTrue);
      expect(auth.canVerify, isTrue);
      for (final c in AssetCategory.values) {
        expect(auth.canVerifyCategory(c), isTrue);
        expect(auth.canApproveDelete(c), isTrue);
      }
    });

    test(
      'ability verify.* tanpa role khusus tetap verifikator (seperti web)',
      () async {
        final auth = await _authWith(
          roles: ['PETUGAS'],
          abilities: ['verify.mataAir'],
        );
        expect(auth.canVerify, isTrue);
        expect(auth.canVerifyCategory(AssetCategory.mataAir), isTrue);
      },
    );
  });

  group('VerificationService (endpoint sama dengan website)', () {
    late List<http.Request> requests;
    late VerificationService service;

    Future<void> setUpService(
      http.Response Function(http.Request) handler,
    ) async {
      requests = [];
      final auth = await _authWith(roles: ['VERIFIKATOR']);
      service = VerificationService(
        auth,
        PublicMapTokenService(),
        client: MockClient((request) async {
          requests.add(request);
          return handler(request);
        }),
      );
    }

    test(
      'verify: "perlu perbaikan" dikirim sebagai "verifikasi ulang"',
      () async {
        await setUpService((_) => http.Response('{"success":true}', 200));
        final status = await service.verify(
          AssetCategory.intakeSungai,
          12,
          status: 'perlu perbaikan',
          note: '[]',
        );
        expect(status, 'verifikasi ulang');
        final r = requests.single;
        expect(r.method, 'PATCH');
        expect(r.url.path, '/api/verify/sungai/12');
        expect(r.headers['Authorization'], 'Bearer tok');
        expect(jsonDecode(r.body), {
          'verify_status': 'verifikasi ulang',
          'verify_note': '[]',
        });
      },
    );

    test('saveNote mengirim seluruh percakapan ke verify-note', () async {
      await setUpService(
        (r) => http.Response(
          jsonEncode({
            'success': true,
            'verify_note': jsonDecode(r.body)['verify_note'],
          }),
          200,
        ),
      );
      final saved = await service.saveNote(AssetCategory.pahAbsah, 5, [
        newVerifierMessage('Mohon lengkapi foto'),
      ]);
      expect(
        requests.single.url.path,
        '/api/verify-note/penampunganAirHujan/5',
      );
      expect(parseVerificationChat(saved).single.text, 'Mohon lengkapi foto');
    });

    test('pesan 403 dari server diteruskan ke pengguna', () async {
      await setUpService(
        (_) => http.Response(
          '{"message":"Status verifikasi hanya dapat diubah oleh verifikator."}',
          403,
        ),
      );
      expect(
        () => service.verify(
          AssetCategory.sumur,
          1,
          status: 'terverifikasi',
          note: null,
        ),
        throwsA(
          isA<VerificationException>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('hanya dapat diubah'),
              contains('Hubungi admin SIATAB'),
            ),
          ),
        ),
      );
    });

    test('daftar pengajuan hapus: query & parsing', () async {
      await setUpService(
        (_) => http.Response(
          jsonEncode({
            'data': {
              'data': [
                {
                  'id': 3,
                  'nama_objek': 'Mata Air Lama',
                  'kodefikasi': 'MA-1',
                  'nm_balai': 'BWS Y',
                  'delete_request_note': 'Duplikat',
                  'delete_requested_at': '2026-12-01 10:00:00',
                },
                {
                  'id': 4,
                  'nama_objek': 'Mata Air Baru',
                  'delete_requested_at': '2026-12-10 08:00:00',
                },
              ],
            },
          }),
          200,
        ),
      );
      final items = await service.deleteRequests(AssetCategory.mataAir);
      final r = requests.single;
      expect(r.method, 'POST');
      expect(r.url.path, '/api/data/mataAir');
      final where = jsonDecode(r.body)['data']['where'];
      expect(where, [
        ['mata_air.delete_status', '=', 'pengajuan hapus'],
      ]);
      expect(items.map((i) => i.id), [4, 3]);
      expect(items.last.note, 'Duplikat');
      expect(items.last.balai, 'BWS Y');
    });

    test('setujui & tolak hapus memanggil endpoint yang benar', () async {
      await setUpService((_) => http.Response('{"success":true}', 200));
      await service.approveDelete(AssetCategory.embung, 9, '');
      await service.rejectDelete(AssetCategory.sumur, 7, 'Masih dipakai');
      expect(requests.map((r) => r.url.path), [
        '/api/embung/9/approveDelete',
        '/api/sumur/7/rejectDelete',
      ]);
      expect(jsonDecode(requests.last.body), {
        'delete_decision_note': 'Masih dipakai',
      });
      expect(
        () => service.rejectDelete(AssetCategory.sumur, 7, '  '),
        throwsA(isA<VerificationException>()),
      );
    });

    test('status verifikasi diambil bertahap lewat /api/data', () async {
      var call = 0;
      await setUpService((r) {
        call++;
        final body = jsonDecode(r.body)['data'];
        expect(body['select'], ['pah.id', 'pah.verify_status']);
        // Halaman pertama penuh (5000), halaman kedua sisa.
        final rows = call == 1
            ? [
                for (var i = 0; i < 5000; i++)
                  {'id': i, 'verify_status': 'terverifikasi'},
              ]
            : [
                {'id': 5000, 'verify_status': null},
              ];
        return http.Response(
          jsonEncode({
            'data': {'data': rows},
          }),
          200,
        );
      });
      final map = await service.fetchVerifyStatuses(AssetCategory.pahAbsah);
      expect(requests.map((r) => r.url.path).toSet(), {
        '/api/data/penampunganAirHujan',
      });
      expect(requests, hasLength(2));
      expect(map, hasLength(5001));
      expect(map[0], 'terverifikasi');
      expect(map.containsKey(5000), isTrue);
      expect(map[5000], isNull);
    });

    test('jumlah pengajuan hapus per kategori', () {
      final counts = VerificationService.parsePendingCounts({
        'success': true,
        'data': {'sumur': 2, 'pah': 1, 'monev': 5},
      });
      expect(counts, {AssetCategory.sumur: 2, AssetCategory.pahAbsah: 1});
    });

    test('id numerik dari id aset aplikasi', () {
      const asset = WaterAsset(
        id: 'intakeSungai-321',
        category: AssetCategory.intakeSungai,
        name: 'x',
        lat: 0,
        lng: 0,
        statusOperasi: null,
      );
      expect(VerificationService.rawId(asset), 321);
    });
  });

  test('"belum terverifikasi" tidak dihitung terverifikasi', () {
    expect(
      WaterAsset.verifyKindOf('belum terverifikasi'),
      VerifyKind.unverified,
    );
    expect(WaterAsset.verifyKindOf('terverifikasi'), VerifyKind.verified);
    expect(WaterAsset.verifyKindOf('verifikasi ulang'), VerifyKind.reverify);
  });
}

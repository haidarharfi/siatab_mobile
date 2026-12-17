import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/water_asset.dart';

/// Peran pengguna yang ditentukan dari `role_names` pada `GET /api/user`.
enum UserRole { admin, operator, pengawas, verifikator }

extension UserRoleInfo on UserRole {
  String get label => switch (this) {
    UserRole.admin => 'Admin',
    UserRole.operator => 'Operator',
    UserRole.pengawas => 'Pengawas',
    UserRole.verifikator => 'Verifikator',
  };
}

/// Mode pratinjau peran pada UI untuk menguji tampilan Guest, Operator, Admin, dan Pengawas.
enum AuthPreviewRole { guest, operator, admin, pengawas, verifikator }

extension AuthPreviewRoleInfo on AuthPreviewRole {
  String get label => switch (this) {
    AuthPreviewRole.guest => 'Guest',
    AuthPreviewRole.operator => 'Operator',
    AuthPreviewRole.admin => 'Admin',
    AuthPreviewRole.pengawas => 'Pengawas',
    AuthPreviewRole.verifikator => 'Verifikator',
  };

  String get description => switch (this) {
    AuthPreviewRole.guest => 'Akses publik • Tab Tata Kelola Data tersembunyi',
    AuthPreviewRole.operator => 'Petugas Balai • Akses penuh input & peta',
    AuthPreviewRole.admin => 'Administrator Pusat • Seluruh balai & data',
    AuthPreviewRole.pengawas => 'Pengawas Lapangan • Monitoring & verifikasi',
    AuthPreviewRole.verifikator =>
      'Verifikator • Verifikasi data & persetujuan hapus',
  };
}

class AuthService extends ChangeNotifier {
  static const baseUrl = 'https://siatab.sda.pu.go.id';
  static const _tokenKey = 'siatab_access_token';
  static const _expiryKey = 'siatab_token_expiry';
  static const _sessionKey = 'siatab_session';

  String? _token;
  DateTime? _expiry;
  bool _initialized = false;

  UserRole _role = UserRole.admin;
  String? _userName;
  String? _email;
  int? _balaiId;
  String? _balaiNama;

  /// Semua balai wilayah kerja akun (role_has_balai via `balais` di
  /// `GET /api/user`). Akun verifikator per wilayah memegang banyak balai.
  List<String> _balais = const [];
  List<String> _roleNames = const [];
  Set<String> _abilities = const {};
  AuthPreviewRole? _previewRole;

  bool get isInitialized => _initialized;
  bool get isPreviewing => _previewRole != null;
  AuthPreviewRole? get previewRole => _previewRole;

  bool get isLoggedIn => switch (_previewRole) {
    AuthPreviewRole.guest => false,
    AuthPreviewRole.operator ||
    AuthPreviewRole.admin ||
    AuthPreviewRole.pengawas ||
    AuthPreviewRole.verifikator => true,
    null => _token != null,
  };

  String? get token => _token;

  /// Kunci cache lokal; guest dan tiap akun punya ruang cache sendiri.
  /// Saat pratinjau tanpa token asli, tetap gunakan scope `'public'` agar
  /// data cache tetap tampil.
  String get cacheScope {
    if (_token == null) return 'public';
    final identity = _email ?? _userName ?? _role.name;
    return 'user:$identity';
  }

  UserRole get role => switch (_previewRole) {
    AuthPreviewRole.operator => UserRole.operator,
    AuthPreviewRole.admin => UserRole.admin,
    AuthPreviewRole.pengawas => UserRole.pengawas,
    AuthPreviewRole.verifikator => UserRole.verifikator,
    AuthPreviewRole.guest || null => _role,
  };

  bool get isAdmin => role == UserRole.admin;
  bool get isOperator => role == UserRole.operator;
  bool get isPengawas => role == UserRole.pengawas;
  bool get isVerifikator => role == UserRole.verifikator;

  bool _hasRoleName(Set<String> names) =>
      _roleNames.any((r) => names.contains(r.trim().toLowerCase()));

  /// Superadmin (sama dengan `isSuperadminUser` website).
  bool get isSuperadmin =>
      _previewRole == null && _hasRoleName(const {'superadmin', 'super admin'});

  /// Peran yang oleh backend diperlakukan setara superadmin untuk verifikasi
  /// (RestrictsVerificationStatusToSuperadmin: superadmin / admin).
  bool get _isGlobalVerifier =>
      _previewRole == null &&
      _hasRoleName(const {'superadmin', 'super admin', 'admin'});

  /// Boleh mengubah status verifikasi (canUpdateVerificationStatus website):
  /// superadmin, role VERIFIKATOR, atau punya ability `verify.*`.
  bool get canVerify {
    if (_previewRole != null) {
      return _previewRole == AuthPreviewRole.verifikator;
    }
    if (_token == null) return false;
    return _isGlobalVerifier ||
        _hasRoleName(const {'verifikator'}) ||
        _abilities.any((a) => a.startsWith('verify.'));
  }

  /// Ability `verify.{x}` per kategori (sesuai middleware route backend).
  static String verifyAbility(AssetCategory c) => switch (c) {
    AssetCategory.sumur => 'verify.sumur',
    AssetCategory.mataAir => 'verify.mataAir',
    AssetCategory.intakeSungai => 'verify.sungai',
    AssetCategory.pahAbsah => 'verify.pah',
    AssetCategory.embung => 'verify.embung',
  };

  /// Nama model API (`/api/{model}`) per kategori.
  static String apiModel(AssetCategory c) => switch (c) {
    AssetCategory.sumur => 'sumur',
    AssetCategory.mataAir => 'mataAir',
    AssetCategory.intakeSungai => 'sungai',
    AssetCategory.pahAbsah => 'penampunganAirHujan',
    AssetCategory.embung => 'embung',
  };

  /// Boleh memverifikasi kategori ini (status + percakapan).
  bool canVerifyCategory(AssetCategory c) {
    if (!canVerify) return false;
    if (_previewRole != null || _isGlobalVerifier) return true;
    return can(verifyAbility(c)) || can('${apiModel(c)}.update');
  }

  /// Boleh menyetujui/menolak pengajuan hapus kategori ini.
  bool canApproveDelete(AssetCategory c) {
    if (_previewRole != null) {
      return _previewRole == AuthPreviewRole.verifikator;
    }
    if (_token == null) return false;
    return _isGlobalVerifier || can('${apiModel(c)}.approveDelete');
  }

  bool get canApproveAnyDelete => AssetCategory.values.any(canApproveDelete);

  /// Ditempelkan ke pesan "tidak punya izin": hak akses diatur admin di
  /// website SIATAB (role, permission, balai), bukan dari aplikasi.
  static const contactAdminHint =
      'Hubungi admin SIATAB untuk menambah hak akses (diatur lewat website).';

  /// Kategori yang boleh diverifikasi akun ini (untuk ringkasan hak akses).
  List<AssetCategory> get verifiableCategories => [
    for (final c in AssetCategory.values)
      if (canVerifyCategory(c)) c,
  ];

  /// Kategori yang pengajuan hapusnya boleh disetujui/ditolak akun ini.
  List<AssetCategory> get deleteApprovalCategories => [
    for (final c in AssetCategory.values)
      if (canApproveDelete(c)) c,
  ];

  /// Ringkasan cakupan wilayah: "Semua balai (nasional)" atau "N balai".
  String get wilayahLabel {
    if (!isLoggedIn) return '-';
    final keys = visibleBalaiKeys;
    if (keys == null) return 'Semua balai (nasional)';
    return '${keys.length} balai';
  }

  String get currentStateLabel => isLoggedIn ? role.label : 'Guest';

  String? get userName => _previewRole != null && isLoggedIn
      ? (_userName ?? 'Pratinjau ${role.label}')
      : _userName;

  String? get email => _previewRole != null && isLoggedIn
      ? (_email ?? '${role.name}@siatab.pu.go.id')
      : _email;

  int? get balaiId => _balaiId;
  String? get balaiNama => _balaiNama;
  List<String> get balais => List.unmodifiable(_balais);

  /// Role global (superadmin/admin) melihat seluruh balai, sama seperti
  /// `roles.global` di backend.
  bool get isGlobalRole => _isGlobalVerifier;

  /// Nama balai (huruf kecil) yang boleh dilihat akun ini; `null` = semua.
  /// Operator lama tanpa `balais` tetap memakai balai tunggalnya.
  Set<String>? get visibleBalaiKeys {
    if (_previewRole != null || _token == null || _isGlobalVerifier) {
      return null;
    }
    final names = {
      for (final b in _balais)
        if (b.trim().isNotEmpty) b.trim().toLowerCase(),
    };
    if (names.isEmpty && isOperator && (_balaiNama ?? '').isNotEmpty) {
      names.add(_balaiNama!.trim().toLowerCase());
    }
    return names.isEmpty ? null : names;
  }

  List<String> get roleNames => List.unmodifiable(_roleNames);
  Set<String> get abilities => Set.unmodifiable(_abilities);

  void setPreviewRole(AuthPreviewRole? preview) {
    if (_previewRole == preview) return;
    _previewRole = preview;
    notifyListeners();
  }

  void clearPreviewRole() => setPreviewRole(null);

  bool can(String action) => _abilities.contains(action);

  Future<void> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final storedToken = prefs.getString(_tokenKey);
    final storedExpiry = prefs.getString(_expiryKey);
    final storedSession = prefs.getString(_sessionKey);

    final expiry = storedExpiry != null
        ? DateTime.tryParse(storedExpiry)
        : null;
    final valid =
        storedToken != null &&
        storedSession != null &&
        expiry != null &&
        expiry.isAfter(DateTime.now());

    if (valid) {
      _token = storedToken;
      _expiry = expiry;
      try {
        final data = jsonDecode(storedSession) as Map<String, dynamic>;
        _applySession(data);
        // Segarkan role/izin/balai dari server di latar belakang (mis. sesi
        // lama belum menyimpan `balais`, atau wilayah kerja berubah).
        unawaited(refreshProfile());
      } catch (_) {
        await _clearStoredSession(prefs);
      }
    } else {
      await _clearStoredSession(prefs);
    }

    _initialized = true;
    notifyListeners();
  }

  Future<String?> login(String username, String password) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/login/'),
            body: {'username': username, 'password': password},
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 429) {
        return 'Terlalu banyak percobaan login. Coba lagi beberapa saat lagi.';
      }
      if (response.statusCode == 422) {
        return _messageFromBody(response.body) ??
            'Verifikasi tambahan diperlukan. Coba lagi beberapa saat lagi.';
      }
      if (response.statusCode != 200) {
        return 'Login gagal. Periksa kembali username dan password.';
      }

      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final accessToken = body['access_token'] as String?;
      final expiresAt = body['expires_at'] as String?;

      if (accessToken == null) {
        return 'Respons server tidak valid.';
      }

      final profile = await _fetchProfile(accessToken);
      if (profile == null) {
        return 'Login berhasil, tetapi data akun gagal diambil. Coba lagi.';
      }

      _applyProfile(profile);

      _token = accessToken;
      _expiry = expiresAt != null ? DateTime.tryParse(expiresAt) : null;
      _previewRole = null;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, accessToken);
      if (_expiry != null) {
        await prefs.setString(_expiryKey, _expiry!.toIso8601String());
      }
      await prefs.setString(_sessionKey, jsonEncode(_sessionJson()));

      notifyListeners();
      return null;
    } on TimeoutException {
      return 'Koneksi ke server timeout. Periksa jaringan Anda.';
    } on SocketException {
      return 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.';
    } catch (_) {
      return 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.';
    }
  }

  /// Memperbarui profil akun yang sedang login; gagal = sesi lama tetap.
  Future<void> refreshProfile() async {
    final token = _token;
    if (token == null) return;
    final profile = await _fetchProfile(token);
    if (profile == null || _token != token) return;
    _applyProfile(profile);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, jsonEncode(_sessionJson()));
    notifyListeners();
  }

  /// Mengambil profil lengkap (role, balai, ability) setelah login.
  Future<Map<String, dynamic>?> _fetchProfile(String token) async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/api/user'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) return null;

      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final data = body['data'];
      return data is Map<String, dynamic> ? data : null;
    } catch (_) {
      return null;
    }
  }

  void _applyProfile(Map<String, dynamic> data) {
    _userName = data['name'] as String?;
    _email = data['email'] as String?;

    final balai = data['balai'];
    if (balai is Map<String, dynamic>) {
      _balaiId = (balai['id'] as num?)?.toInt();
      _balaiNama = balai['nama'] as String?;
    } else {
      _balaiId = null;
      _balaiNama = null;
    }
    _balais = [
      for (final item in (data['balais'] as List?) ?? const [])
        if (item is Map && item['nama'] is String) item['nama'] as String,
    ];

    _roleNames = ((data['role_names'] as List?) ?? [])
        .map((e) => e.toString())
        .toList(growable: false);

    final ability = (data['ability'] as List?) ?? [];
    _abilities = {
      for (final item in ability)
        if (item is Map<String, dynamic> && item['action'] is String)
          item['action'] as String,
    };

    _role = _detectRole(_roleNames.join(' '));
  }

  UserRole _detectRole(String roles) {
    final upper = roles.toUpperCase();
    // Superadmin bisa juga memegang role VERIFIKATOR: tetap tampil Admin
    // (izin verifikasinya tetap terbaca lewat canVerify).
    if (_hasRoleName(const {'superadmin', 'super admin'})) {
      return UserRole.admin;
    }
    if (upper.contains('VERIFIKATOR') || upper.contains('VERIFIER')) {
      return UserRole.verifikator;
    }
    if (upper.contains('PENGAWAS') || upper.contains('SUPERVISOR')) {
      return UserRole.pengawas;
    }
    if (upper.contains('OPERATOR')) return UserRole.operator;
    if (upper.contains('ADMIN')) return UserRole.admin;
    // Peran tak dikenal: anggap operator bila punya balai (lebih terbatas).
    return _balaiNama != null ? UserRole.operator : UserRole.admin;
  }

  void _applySession(Map<String, dynamic> data) {
    _userName = data['name'] as String?;
    _email = data['email'] as String?;
    _balaiId = (data['balai_id'] as num?)?.toInt();
    _balaiNama = data['balai_nama'] as String?;
    _balais = ((data['balais'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList(growable: false);
    _roleNames = ((data['role_names'] as List?) ?? [])
        .map((e) => e.toString())
        .toList(growable: false);
    _abilities = ((data['abilities'] as List?) ?? [])
        .map((e) => e.toString())
        .toSet();

    // Peran dihitung ulang dari role_names supaya sesi lama ikut mengenali
    // peran baru (mis. VERIFIKATOR); nilai tersimpan hanya cadangan.
    final roleName = data['role'] as String?;
    _role = _roleNames.isNotEmpty
        ? _detectRole(_roleNames.join(' '))
        : UserRole.values.firstWhere(
            (r) => r.name == roleName,
            orElse: () => UserRole.admin,
          );
  }

  Map<String, dynamic> _sessionJson() => {
    'role': _role.name,
    'name': _userName,
    'email': _email,
    'balai_id': _balaiId,
    'balai_nama': _balaiNama,
    'balais': _balais,
    'role_names': _roleNames,
    'abilities': _abilities.toList(),
  };

  String? _messageFromBody(String body) {
    try {
      final json = jsonDecode(body) as Map<String, dynamic>;
      return json['message'] as String?;
    } catch (_) {
      return null;
    }
  }

  Future<void> _clearStoredSession(SharedPreferences prefs) async {
    _token = null;
    _expiry = null;
    _resetProfile();
    await prefs.remove(_tokenKey);
    await prefs.remove(_expiryKey);
    await prefs.remove(_sessionKey);
  }

  void _resetProfile() {
    _role = UserRole.admin;
    _userName = null;
    _email = null;
    _balaiId = null;
    _balaiNama = null;
    _balais = const [];
    _roleNames = const [];
    _abilities = const {};
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    _previewRole = null;
    await _clearStoredSession(prefs);
    notifyListeners();
  }
}

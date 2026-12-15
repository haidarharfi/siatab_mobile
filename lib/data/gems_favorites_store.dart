import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Daftar alat GeMS yang dipantau (disematkan) pengguna.
///
/// Disimpan hanya di perangkat ini (SharedPreferences), tidak dikirim ke
/// server.
class GemsFavoritesStore extends ChangeNotifier {
  static const _prefsKey = 'gems_favorites_v1';

  final Set<String> _kodes = <String>{};
  bool _loaded = false;

  bool get loaded => _loaded;
  Set<String> get kodes => Set.unmodifiable(_kodes);
  int get count => _kodes.length;

  bool contains(String kodeIntegrasi) => _kodes.contains(kodeIntegrasi);

  Future<void> load() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      _kodes
        ..clear()
        ..addAll(prefs.getStringList(_prefsKey) ?? const []);
    } catch (error) {
      debugPrint('Gagal membaca alat dipantau: $error');
    }
    _loaded = true;
    notifyListeners();
  }

  /// Tambah/hapus alat dari daftar pantauan. Mengembalikan status barunya.
  Future<bool> toggle(String kodeIntegrasi) async {
    final added = _kodes.add(kodeIntegrasi);
    if (!added) _kodes.remove(kodeIntegrasi);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefsKey, _kodes.toList()..sort());
    } catch (error) {
      debugPrint('Gagal menyimpan alat dipantau: $error');
    }
    return added;
  }
}

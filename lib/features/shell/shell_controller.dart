import 'package:flutter/foundation.dart';

/// Menjembatani tab Data dan Peta: saat pengguna memilih "Lihat di Peta" untuk
/// satu BWS, shell berpindah ke tab Peta dan peta menyaring aset balai tsb.
class ShellController extends ChangeNotifier {
  String? _balaiFilter;
  int _mapRequestId = 0;
  int _manualMapRequestId = 0;

  String? get balaiFilter => _balaiFilter;
  int get mapRequestId => _mapRequestId;
  int get manualMapRequestId => _manualMapRequestId;

  void openMapForBalai(String balai) {
    _balaiFilter = balai;
    _mapRequestId++;
    notifyListeners();
  }

  void openMapManual() {
    _balaiFilter = null;
    _manualMapRequestId++;
    notifyListeners();
  }

  void clearBalaiFilter() {
    if (_balaiFilter == null) return;
    _balaiFilter = null;
    notifyListeners();
  }
}

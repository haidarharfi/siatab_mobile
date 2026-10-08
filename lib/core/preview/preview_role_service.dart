import 'package:flutter/foundation.dart';

/// Dummy role switch khusus preview UI operator.
/// Tidak mengubah AuthService / API login sama sekali.
enum PreviewRole { admin, operator }

class PreviewRoleService extends ChangeNotifier {
  PreviewRole _role = PreviewRole.operator;

  PreviewRole get role => _role;
  bool get isOperator => _role == PreviewRole.operator;

  void setRole(PreviewRole role) {
    if (_role == role) return;
    _role = role;
    notifyListeners();
  }
}

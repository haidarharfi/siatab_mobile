import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/preview/preview_role_service.dart';
import '../admin/data/data_list_screen.dart';
import '../admin/map/map_screen.dart';
import '../operator/menu/operator_menu_screen.dart';

/// Shell utama: Peta + Data (admin-lihat) + Kelola (hub kategori operator).
/// Hub kategori: ketuk kategori → list datanya → FAB (+) untuk tambah draft.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // Operator demo langsung mendarat di tab Kelola.
    if (context.read<PreviewRoleService>().isOperator) {
      _index = 2;
    }
  }

  static const _screens = [
    MapScreen(),
    DataListScreen(),
    OperatorMenuScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _screens),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (value) => setState(() => _index = value),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map_rounded), label: 'Peta'),
            NavigationDestination(icon: Icon(Icons.list_alt_outlined), selectedIcon: Icon(Icons.list_alt_rounded), label: 'Data'),
            NavigationDestination(icon: Icon(Icons.folder_copy_outlined), selectedIcon: Icon(Icons.folder_copy_rounded), label: 'Kelola'),
          ],
        ),
      ),
    );
  }
}

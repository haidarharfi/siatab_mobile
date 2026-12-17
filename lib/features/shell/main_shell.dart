import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/auth_service.dart';
import '../../data/water_asset_repository.dart';
import '../account/account_screen.dart';
import '../admin/data/data_list_screen.dart';
import '../admin/map/map_screen.dart';
import '../auth/login_screen.dart';
import '../operator/menu/operator_menu_screen.dart';
import 'shell_controller.dart';

/// Shell utama: Peta + Infrastruktur ATAB + (Tata Kelola Data) + Login/Role.
/// Guest melihat Peta, Infrastruktur ATAB, dan tombol Login; pengguna login
/// melihat tab Tata Kelola Data serta badge peran dinamis (Operator/Admin/Pengawas).
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  int _lastMapRequestId = 0;
  bool? _wasRealLoggedIn;

  late final AnimationController _tabController;
  late final Animation<double> _tabFade;
  late final Animation<Offset> _tabSlide;

  @override
  void initState() {
    super.initState();
    _tabController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      value: 1,
    );
    final curved = CurvedAnimation(
      parent: _tabController,
      curve: Curves.easeOutCubic,
    );
    _tabFade = Tween<double>(begin: 0.35, end: 1).animate(curved);
    _tabSlide = Tween<Offset>(
      begin: const Offset(0, 0.02),
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _selectTab(int value) {
    if (value == _index) return;
    setState(() => _index = value);
    _tabController.forward(from: 0);
  }

  void _openLoginScreen() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  void _onDestinationSelected(int value, {required bool loggedIn}) {
    // Saat Guest mengetuk tab Login (index 2), langsung buka halaman Login.
    if (!loggedIn && value == 2) {
      _openLoginScreen();
      return;
    }

    final shell = context.read<ShellController>();
    if (value == 0 && (_index != 0 || shell.balaiFilter != null)) {
      shell.openMapManual();
    }
    _selectTab(value);
  }

  (String, IconData, IconData) _roleTabSpec(AuthService auth) {
    if (!auth.isLoggedIn) {
      return ('Login', Icons.login_rounded, Icons.login_rounded);
    }
    return switch (auth.role) {
      UserRole.operator => (
        'Operator',
        Icons.verified_user_outlined,
        Icons.verified_user_rounded,
      ),
      UserRole.admin => (
        'Admin',
        Icons.admin_panel_settings_outlined,
        Icons.admin_panel_settings_rounded,
      ),
      UserRole.pengawas => (
        'Pengawas',
        Icons.shield_outlined,
        Icons.shield_rounded,
      ),
      UserRole.verifikator => (
        'Verifikator',
        Icons.fact_check_outlined,
        Icons.fact_check_rounded,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final shell = context.watch<ShellController>();
    final loggedIn = auth.isLoggedIn;
    final realLoggedIn = auth.token != null;

    if (shell.mapRequestId != _lastMapRequestId) {
      _lastMapRequestId = shell.mapRequestId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _selectTab(0);
      });
    }

    if (_wasRealLoggedIn == null) {
      _wasRealLoggedIn = realLoggedIn;
    } else if (_wasRealLoggedIn != realLoggedIn) {
      _wasRealLoggedIn = realLoggedIn;
      _index = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final repository = context.read<WaterAssetRepository>();
        repository.clear();
        repository.loadInitial();
      });
    }

    final screens = loggedIn
        ? const <Widget>[
            MapScreen(),
            DataListScreen(),
            OperatorMenuScreen(),
            AccountScreen(),
          ]
        : const <Widget>[MapScreen(), DataListScreen()];

    final safeIndex = _index.clamp(0, screens.length - 1);
    final (roleLabel, roleIcon, roleActiveIcon) = _roleTabSpec(auth);

    final destinations = <_NavItemData>[
      const _NavItemData(
        label: 'Peta',
        icon: Icons.map_outlined,
        selectedIcon: Icons.map_rounded,
      ),
      const _NavItemData(
        label: 'Infrastruktur ATAB',
        icon: Icons.layers_outlined,
        selectedIcon: Icons.layers_rounded,
      ),
      if (loggedIn)
        const _NavItemData(
          label: 'Tata Kelola Data',
          icon: Icons.folder_copy_outlined,
          selectedIcon: Icons.folder_copy_rounded,
        ),
      _NavItemData(
        label: roleLabel,
        icon: roleIcon,
        selectedIcon: roleActiveIcon,
        isRoleBadge: loggedIn,
      ),
    ];

    return Scaffold(
      body: FadeTransition(
        opacity: _tabFade,
        child: SlideTransition(
          position: _tabSlide,
          child: IndexedStack(index: safeIndex, children: screens),
        ),
      ),
      bottomNavigationBar: _DockedBottomNavBar(
        selectedIndex: safeIndex,
        items: destinations,
        onTap: (value) => _onDestinationSelected(value, loggedIn: loggedIn),
      ),
    );
  }
}

class _NavItemData {
  const _NavItemData({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.isRoleBadge = false,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool isRoleBadge;
}

class _DockedBottomNavBar extends StatelessWidget {
  const _DockedBottomNavBar({
    required this.selectedIndex,
    required this.items,
    required this.onTap,
  });

  final int selectedIndex;
  final List<_NavItemData> items;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.cardBorder, width: 1)),
        boxShadow: AppShadows.bottomBar,
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _DockedNavItem(
                    item: items[i],
                    selected: i == selectedIndex,
                    onTap: () => onTap(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DockedNavItem extends StatelessWidget {
  const _DockedNavItem({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _NavItemData item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeColor = item.isRoleBadge
        ? AppColors.accentBlue
        : AppColors.primary;
    final color = selected ? activeColor : AppColors.textMuted;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              decoration: BoxDecoration(
                color: selected
                    ? activeColor.withValues(alpha: 0.12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                selected ? item.selectedIcon : item.icon,
                size: 21,
                color: color,
              ),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                item.label,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                  letterSpacing: -0.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

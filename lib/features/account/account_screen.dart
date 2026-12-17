import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/auth_service.dart';
import '../../models/water_asset.dart';
import '../auth/login_screen.dart';

/// Tab Akun — profil pengguna yang sedang masuk + tombol keluar.
/// Saat belum login, tab ini menjadi pintu masuk ke halaman login.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  void _openLogin(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Keluar'),
        content: const Text('Yakin ingin keluar dari akun ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.tidakAktif,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 20),
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<AuthService>().logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    if (!auth.isLoggedIn) {
      return _GuestAccount(onLogin: () => _openLogin(context));
    }
    final name = auth.userName?.trim().isNotEmpty == true
        ? auth.userName!.trim()
        : 'Pengguna SIATAB';
    final email = auth.email?.trim().isNotEmpty == true ? auth.email! : '-';
    final roleLabel = auth.role.label;
    final initial = name.substring(0, 1).toUpperCase();

    return Scaffold(
      appBar: AppBar(title: Text('Akun • $roleLabel')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: AppDecorations.card(),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    initial,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(
                          context,
                        ).textTheme.titleLarge?.copyWith(fontSize: 18),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _RoleChip(label: roleLabel, color: AppColors.primary),
                          if (auth.isOperator && auth.balaiNama != null)
                            _RoleChip(
                              label: auth.balaiNama!,
                              color: AppColors.accent,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: AppDecorations.card(),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  _InfoRow(
                    icon: Icons.badge_outlined,
                    label: 'Peran',
                    value: roleLabel,
                  ),
                  const Divider(height: 1),
                  if (auth.balais.length > 1)
                    ExpansionTile(
                      leading: const Icon(
                        Icons.water_drop_outlined,
                        size: 20,
                        color: Color(0xFF7B93A0),
                      ),
                      title: const Text(
                        'Balai Wilayah Kerja',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF7B93A0),
                        ),
                      ),
                      subtitle: Text(
                        '${auth.balais.length} balai',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF10262E),
                        ),
                      ),
                      shape: const Border(),
                      children: [
                        for (final b in auth.balais)
                          ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.only(
                              left: 72,
                              right: 16,
                            ),
                            title: Text(b),
                          ),
                      ],
                    )
                  else
                    _InfoRow(
                      icon: Icons.water_drop_outlined,
                      label: 'Balai',
                      value:
                          auth.balaiNama ??
                          (auth.balais.isNotEmpty ? auth.balais.first : '-'),
                    ),
                  const Divider(height: 1),
                  _InfoRow(
                    icon: Icons.email_outlined,
                    label: 'Email',
                    value: email,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _AccessCard(auth: auth),
          const SizedBox(height: 24),
          if (auth.token != null)
            OutlinedButton.icon(
              onPressed: () => _confirmLogout(context),
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Keluar dari Akun'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.tidakAktif,
                side: const BorderSide(color: AppColors.tidakAktif, width: 1.2),
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          else
            FilledButton.icon(
              onPressed: () => _openLogin(context),
              icon: const Icon(Icons.login_rounded, size: 18),
              label: const Text('Masuk dengan Akun Resmi'),
            ),
        ],
      ),
    );
  }
}

class _GuestAccount extends StatelessWidget {
  const _GuestAccount({required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Akun')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: AppDecorations.card(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.public_rounded,
                        size: 28,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Mode Publik',
                            style: Theme.of(
                              context,
                            ).textTheme.titleLarge?.copyWith(fontSize: 18),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Belum masuk ke akun',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF7B93A0),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Semua data infrastruktur dapat dilihat tanpa login. '
                  'Untuk menambah atau mengelola data, masuk dengan akun '
                  'operator BBWS atau admin.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: Color(0xFF4C6470),
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: onLogin,
                  icon: const Icon(Icons.login_rounded, size: 18),
                  label: const Text('Masuk ke Akun'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: AppDecorations.card(),
            child: const Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  _InfoRow(
                    icon: Icons.map_outlined,
                    label: 'Peta',
                    value: 'Marker aset dan layer tematik publik',
                  ),
                  Divider(height: 1),
                  _InfoRow(
                    icon: Icons.list_alt_outlined,
                    label: 'Data',
                    value: 'Daftar infrastruktur, hanya dapat dilihat',
                  ),
                  Divider(height: 1),
                  _InfoRow(
                    icon: Icons.lock_outline_rounded,
                    label: 'Kelola',
                    value: 'Perlu akun operator BBWS atau admin',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ringkasan hak akses akun (hanya-lihat). Role, permission dan balai diatur
/// admin di website SIATAB; aplikasi cukup membaca dan mengikutinya.
class _AccessCard extends StatelessWidget {
  const _AccessCard({required this.auth});

  final AuthService auth;

  static String _categories(List<AssetCategory> list) => list.isEmpty
      ? 'Tidak ada'
      : list.length == AssetCategory.values.length
      ? 'Semua kategori'
      : list.map((c) => c.label).join(', ');

  @override
  Widget build(BuildContext context) {
    final roles = auth.isPreviewing ? <String>[] : auth.roleNames;
    final verify = auth.verifiableCategories;
    final delete = auth.deleteApprovalCategories;
    return Container(
      key: const ValueKey('access-card'),
      decoration: AppDecorations.card(),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Text(
                'HAK AKSES',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: AppColors.primary,
                ),
              ),
            ),
            if (roles.isNotEmpty)
              ExpansionTile(
                initiallyExpanded: roles.length <= 3,
                leading: const Icon(
                  Icons.admin_panel_settings_outlined,
                  size: 20,
                  color: Color(0xFF7B93A0),
                ),
                title: const Text(
                  'Role di SIATAB',
                  style: TextStyle(fontSize: 12, color: Color(0xFF7B93A0)),
                ),
                subtitle: Text(
                  '${roles.length} role',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF10262E),
                  ),
                ),
                shape: const Border(),
                childrenPadding: const EdgeInsets.fromLTRB(72, 0, 16, 12),
                expandedAlignment: Alignment.centerLeft,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final r in roles)
                        _RoleChip(label: r, color: AppColors.primary),
                    ],
                  ),
                ],
              ),
            const Divider(height: 1),
            _InfoRow(
              icon: Icons.map_outlined,
              label: 'Cakupan Wilayah Data',
              value: auth.wilayahLabel,
            ),
            const Divider(height: 1),
            _InfoRow(
              icon: Icons.fact_check_outlined,
              label: 'Verifikasi Data',
              value: _categories(verify),
            ),
            const Divider(height: 1),
            _InfoRow(
              icon: Icons.delete_sweep_outlined,
              label: 'Setujui Pengajuan Hapus',
              value: _categories(delete),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: Text(
                'Hak akses diatur admin melalui website SIATAB. '
                'Perubahan akan terbaca otomatis saat aplikasi dibuka kembali.',
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.4,
                  color: Color(0xFF7B93A0),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleChip extends StatelessWidget {
  const _RoleChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, size: 20, color: const Color(0xFF7B93A0)),
      title: Text(
        label,
        style: const TextStyle(fontSize: 12, color: Color(0xFF7B93A0)),
      ),
      subtitle: Text(
        value,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Color(0xFF10262E),
        ),
      ),
    );
  }
}

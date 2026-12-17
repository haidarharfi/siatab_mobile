import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/auth_service.dart';
import '../theme/app_theme.dart';

/// Quick role-switcher pill in the top header for previewing Guest, Operator,
/// Admin, and Pengawas states across the application.
class RoleSwitcherButton extends StatelessWidget {
  const RoleSwitcherButton({super.key, this.compact = false});

  final bool compact;

  IconData _iconFor(AuthService auth) {
    if (!auth.isLoggedIn) return Icons.public_rounded;
    return switch (auth.role) {
      UserRole.operator => Icons.verified_user_rounded,
      UserRole.admin => Icons.admin_panel_settings_rounded,
      UserRole.pengawas => Icons.shield_rounded,
      UserRole.verifikator => Icons.fact_check_rounded,
    };
  }

  Color _colorFor(AuthService auth) {
    if (!auth.isLoggedIn) return AppColors.textMuted;
    return switch (auth.role) {
      UserRole.operator => AppColors.accentBlue,
      UserRole.admin => AppColors.primary,
      UserRole.pengawas => AppColors.accent,
      UserRole.verifikator => AppColors.aktif,
    };
  }

  void _openSwitcher(BuildContext context) {
    final auth = context.read<AuthService>();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.accentBlueSoft,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.manage_accounts_rounded,
                        color: AppColors.accentBlue,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pratinjau Peran & Akses',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const Text(
                            'Uji tampilan navigasi dan hak akses secara langsung',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                for (final option in AuthPreviewRole.values) ...[
                  _RoleOptionTile(
                    option: option,
                    selected: _isSelected(auth, option),
                    onTap: () {
                      auth.setPreviewRole(option);
                      Navigator.of(sheetContext).pop();
                    },
                  ),
                  if (option != AuthPreviewRole.values.last)
                    const SizedBox(height: 8),
                ],
                if (auth.isPreviewing) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        auth.clearPreviewRole();
                        Navigator.of(sheetContext).pop();
                      },
                      icon: const Icon(Icons.restart_alt_rounded, size: 18),
                      label: const Text('Kembalikan ke Status Sesi Asli'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.cardBorder),
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  bool _isSelected(AuthService auth, AuthPreviewRole option) {
    if (auth.previewRole != null) return auth.previewRole == option;
    if (!auth.isLoggedIn) return option == AuthPreviewRole.guest;
    return switch (auth.role) {
      UserRole.operator => option == AuthPreviewRole.operator,
      UserRole.admin => option == AuthPreviewRole.admin,
      UserRole.pengawas => option == AuthPreviewRole.pengawas,
      UserRole.verifikator => option == AuthPreviewRole.verifikator,
    };
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final color = _colorFor(auth);
    final label = auth.currentStateLabel;

    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Material(
        color: auth.isPreviewing ? AppColors.accentBlueSoft : AppColors.card,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _openSwitcher(context),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 12,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: auth.isPreviewing
                    ? AppColors.accentBlue.withValues(alpha: 0.45)
                    : AppColors.cardBorder,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_iconFor(auth), size: 15, color: color),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: auth.isPreviewing
                        ? AppColors.accentBlue
                        : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 3),
                Icon(
                  Icons.unfold_more_rounded,
                  size: 14,
                  color: auth.isPreviewing
                      ? AppColors.accentBlue
                      : AppColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleOptionTile extends StatelessWidget {
  const _RoleOptionTile({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final AuthPreviewRole option;
  final bool selected;
  final VoidCallback onTap;

  IconData get _icon => switch (option) {
    AuthPreviewRole.guest => Icons.login_rounded,
    AuthPreviewRole.operator => Icons.verified_user_rounded,
    AuthPreviewRole.admin => Icons.admin_panel_settings_rounded,
    AuthPreviewRole.pengawas => Icons.shield_rounded,
    AuthPreviewRole.verifikator => Icons.fact_check_rounded,
  };

  Color get _color => switch (option) {
    AuthPreviewRole.guest => AppColors.textMuted,
    AuthPreviewRole.operator => AppColors.accentBlue,
    AuthPreviewRole.admin => AppColors.primary,
    AuthPreviewRole.pengawas => AppColors.accent,
    AuthPreviewRole.verifikator => AppColors.aktif,
  };

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.accentBlueSoft : AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.accentBlue : AppColors.cardBorder,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(_icon, size: 19, color: _color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option.label,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      option.description,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.accentBlue,
                  size: 20,
                )
              else
                const Icon(
                  Icons.radio_button_unchecked_rounded,
                  color: AppColors.cardBorder,
                  size: 20,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

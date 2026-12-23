import 'package:flutter/material.dart';

import 'operator_theme.dart';

/// Kartu section untuk form operator — mengikuti warna tema aktif
/// (gelap di wizard intake, terang di tempat lain).
/// Dihias dengan ikon + aksen warna di sisi kiri judul.
class OpSectionCard extends StatelessWidget {
  const OpSectionCard({
    super.key,
    required this.title,
    this.subtitle,
    this.icon = Icons.folder_outlined,
    this.accent = OpDark.primary,
    required this.children,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Color accent;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onCard = theme.brightness == Brightness.dark
        ? OpDark.textMain
        : const Color(0xFF10262E);
    final muted = theme.brightness == Brightness.dark
        ? OpDark.textMuted
        : const Color(0xFF7B93A0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.brightness == Brightness.dark ? OpDark.card : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: theme.brightness == Brightness.dark
              ? OpDark.border
              : const Color(0xFFE4EBEF),
        ),
        boxShadow: theme.brightness == Brightness.dark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [accent, accent.withValues(alpha: 0.55)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: Colors.white, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 15,
                        color: onCard,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i != children.length - 1) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

/// Tombol info bulat (i) yang membuka dialog penjelasan field.
class OpInfoButton extends StatelessWidget {
  const OpInfoButton({super.key, required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = dark ? OpDark.textMuted : const Color(0xFF7B93A0);
    return IconButton(
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 36, height: 36),
      tooltip: 'Info $title',
      icon: Icon(Icons.info_outline_rounded, size: 19, color: color),
      onPressed: () {
        showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: Row(
              children: [
                const Icon(Icons.info_outline_rounded, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(title)),
              ],
            ),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Mengerti'),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Text field standar form operator dengan label wajib (*).
class OpTextField extends StatelessWidget {
  const OpTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.required = false,
    this.readOnly = false,
    this.maxLines = 1,
    this.keyboardType,
    this.suffix,
    this.onTap,
    this.validator,
    this.info,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final bool required;
  final bool readOnly;
  final int maxLines;
  final TextInputType? keyboardType;
  final Widget? suffix;
  final VoidCallback? onTap;
  final FormFieldValidator<String>? validator;

  /// Penjelasan field yang ditampilkan lewat tombol info (i).
  final String? info;

  @override
  Widget build(BuildContext context) {
    Widget? suffixIcon = suffix;
    if (info != null) {
      final infoButton = OpInfoButton(title: label, message: info!);
      suffixIcon = suffix == null
          ? infoButton
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [suffix!, infoButton],
            );
    }
    return TextFormField(
      controller: controller,
      readOnly: readOnly,
      maxLines: maxLines,
      keyboardType: keyboardType,
      onTap: onTap,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: Theme.of(context).brightness == Brightness.dark
            ? OpDark.textMain
            : const Color(0xFF10262E),
        fontSize: 14,
      ),
      decoration: InputDecoration(
        labelText: required ? '$label *' : label,
        hintText: hint,
        suffixIcon: suffixIcon,
      ),
      validator:
          validator ??
          (required
              ? (v) => (v == null || v.trim().isEmpty)
                    ? '$label wajib diisi.'
                    : null
              : null),
    );
  }
}

/// Dropdown standar form operator (bawaan Flutter, tanpa paket tambahan).
class OpDropdown extends StatelessWidget {
  const OpDropdown({
    super.key,
    required this.label,
    required this.items,
    this.value,
    this.required = false,
    this.onChanged,
    this.enabled = true,
    this.info,
  });

  final String label;
  final List<String> items;
  final String? value;
  final bool required;
  final ValueChanged<String?>? onChanged;
  final bool enabled;

  /// Penjelasan field yang ditampilkan lewat tombol info (i).
  final String? info;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget? suffixIcon;
    if (!enabled) {
      suffixIcon = const Icon(Icons.lock_outline_rounded, size: 18);
    }
    if (info != null) {
      final infoButton = OpInfoButton(title: label, message: info!);
      suffixIcon = suffixIcon == null
          ? infoButton
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [suffixIcon, infoButton],
            );
    }
    return DropdownButtonFormField<String>(
      initialValue: value,
      dropdownColor: dark ? OpDark.cardAlt : Colors.white,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: dark ? OpDark.textMain : const Color(0xFF10262E),
        fontSize: 14,
      ),
      decoration: InputDecoration(
        labelText: required ? '$label *' : label,
        suffixIcon: suffixIcon,
      ),
      items: [
        for (final item in items)
          DropdownMenuItem(
            value: item,
            child: Text(item, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: enabled ? onChanged : null,
      validator: required
          ? (v) => (v == null || v.isEmpty) ? '$label wajib dipilih.' : null
          : null,
    );
  }
}

/// Pilihan kondisi berbentuk kartu berwarna (pengganti dropdown yang kaku).
/// Opsi baku: Baik / Rusak Ringan / Rusak Berat. Nilai yang disimpan
/// sama persis dengan sebelumnya.
class OpKondisiPicker extends StatelessWidget {
  const OpKondisiPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.allowTidakAda = false,
  });

  final String? value;
  final ValueChanged<String?> onChanged;

  /// Tampilkan opsi "Tidak Ada" (komponen yang memang tidak dibangun),
  /// sama dengan pilihan form website untuk komponen tertentu.
  final bool allowTidakAda;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final options = [
      (
        'Baik',
        Icons.check_circle_rounded,
        OpDark.success,
        dark ? OpDark.successSoft : const Color(0xFFE1F5E8),
      ),
      (
        'Rusak Ringan',
        Icons.build_rounded,
        OpDark.warn,
        dark ? OpDark.warnSoft : const Color(0xFFFBF0DA),
      ),
      (
        'Rusak Berat',
        Icons.warning_rounded,
        OpDark.danger,
        dark ? OpDark.dangerSoft : const Color(0xFFFBE4E4),
      ),
      if (allowTidakAda)
        (
          'Tidak Ada',
          Icons.remove_circle_outline_rounded,
          const Color(0xFF7B93A0),
          dark ? OpDark.cardAlt : const Color(0xFFEFF3F5),
        ),
    ];

    return Column(
      children: [
        for (final (label, icon, color, soft) in options)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _KondisiOption(
              label: label,
              icon: icon,
              color: color,
              soft: soft,
              selected: value == label,
              onTap: () => onChanged(value == label ? null : label),
            ),
          ),
      ],
    );
  }
}

class _KondisiOption extends StatelessWidget {
  const _KondisiOption({
    required this.label,
    required this.icon,
    required this.color,
    required this.soft,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final Color soft;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? soft
                : (dark ? OpDark.cardAlt : const Color(0xFFF6F9FB)),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? color
                  : (dark ? OpDark.border : const Color(0xFFE4EBEF)),
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: selected
                    ? color
                    : (dark ? OpDark.textMuted : const Color(0xFF7B93A0)),
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? color
                        : (dark ? OpDark.textMain : const Color(0xFF10262E)),
                  ),
                ),
              ),
              if (selected)
                Icon(Icons.check_circle_rounded, color: color, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

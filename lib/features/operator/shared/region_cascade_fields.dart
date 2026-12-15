import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/region_repository.dart';
import '../intake_sungai/widgets/op_fields.dart';

/// Callback saat pilihan wilayah berubah. Level di bawah yang diubah selalu
/// dikirim null supaya tidak tersisa pilihan yang sudah tidak cocok.
typedef RegionChanged =
    void Function(
      String? provinsi,
      String? kota,
      String? kecamatan,
      String? kelurahan,
    );

/// Dropdown berjenjang Provinsi → Kota/Kabupaten → Kecamatan → Kelurahan/Desa
/// dengan data asli dari server SIATAB ([RegionRepository]).
///
/// Nilai yang disimpan di form tetap berupa nama wilayah (String), sama
/// seperti sebelumnya, jadi draft lama tetap bisa dibaca.
class RegionCascadeFields extends StatefulWidget {
  const RegionCascadeFields({
    super.key,
    required this.provinsi,
    required this.kota,
    required this.kecamatan,
    required this.kelurahan,
    required this.onChanged,
    this.requiredLevels = const {},
    this.kotaLabel = 'Kota/Kabupaten',
    this.labels = const {},
  });

  final String? provinsi;
  final String? kota;
  final String? kecamatan;
  final String? kelurahan;
  final RegionChanged onChanged;
  final Set<RegionLevel> requiredLevels;
  final String kotaLabel;

  /// Label pengganti per level, mis. "Provinsi Layanan".
  final Map<RegionLevel, String> labels;

  @override
  State<RegionCascadeFields> createState() => _RegionCascadeFieldsState();
}

class _LevelState {
  List<RegionItem>? items;
  int? parentId;
  bool loading = false;
  String? error;
}

class _RegionCascadeFieldsState extends State<RegionCascadeFields> {
  late final RegionRepository _repo = context.read<RegionRepository>();
  final _levels = {
    for (final level in RegionLevel.values) level: _LevelState(),
  };

  @override
  void initState() {
    super.initState();
    _levels[RegionLevel.provinsi]!.loading = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load(RegionLevel.provinsi, null, restoreChain: true);
    });
  }

  String? _valueOf(RegionLevel level) => switch (level) {
    RegionLevel.provinsi => widget.provinsi,
    RegionLevel.kota => widget.kota,
    RegionLevel.kecamatan => widget.kecamatan,
    RegionLevel.kelurahan => widget.kelurahan,
  };

  String _labelOf(RegionLevel level) =>
      widget.labels[level] ?? _defaultLabel(level);

  String _defaultLabel(RegionLevel level) => switch (level) {
    RegionLevel.provinsi => 'Provinsi',
    RegionLevel.kota => widget.kotaLabel,
    RegionLevel.kecamatan => 'Kecamatan',
    RegionLevel.kelurahan => 'Kelurahan/Desa',
  };

  RegionLevel? _childOf(RegionLevel level) {
    final next = level.index + 1;
    return next < RegionLevel.values.length ? RegionLevel.values[next] : null;
  }

  /// Item yang namanya cocok dengan nilai form (tidak peka huruf besar/kecil,
  /// karena data lama bisa tertulis "Jawa Timur" sementara server "JAWA TIMUR").
  RegionItem? _selected(RegionLevel level) {
    final value = _valueOf(level)?.trim().toLowerCase();
    final items = _levels[level]!.items;
    if (value == null || value.isEmpty || items == null) return null;
    for (final item in items) {
      if (item.nama.toLowerCase() == value) return item;
    }
    return null;
  }

  /// [restoreChain] = true hanya saat membuka form/draft: setelah level ini
  /// termuat, level di bawahnya ikut dimuat sesuai nilai yang tersimpan.
  Future<void> _load(
    RegionLevel level,
    int? parentId, {
    bool restoreChain = false,
  }) async {
    final state = _levels[level]!;
    setState(() {
      state
        ..parentId = parentId
        ..items = null
        ..error = null
        ..loading = true;
    });
    // Kosongkan level di bawahnya sampai induknya dipilih lagi.
    for (var child = _childOf(level); child != null; child = _childOf(child)) {
      _levels[child]!
        ..items = null
        ..parentId = null
        ..loading = false
        ..error = null;
    }

    try {
      final items = await _repo.list(level, parentId: parentId);
      if (!mounted || state.parentId != parentId) return;
      setState(() {
        state
          ..items = items
          ..loading = false;
      });
      if (!restoreChain) return;
      final selected = _selected(level);
      final child = _childOf(level);
      if (selected != null && child != null) {
        _load(child, selected.id, restoreChain: true);
      }
    } catch (error) {
      if (!mounted || state.parentId != parentId) return;
      setState(() {
        state
          ..loading = false
          ..error = error.toString();
      });
    }
  }

  void _onPicked(RegionLevel level, String? nama) {
    final values = [
      for (final l in RegionLevel.values)
        if (l.index < level.index)
          _valueOf(l)
        else if (l == level)
          nama
        else
          null,
    ];
    widget.onChanged(values[0], values[1], values[2], values[3]);

    final child = _childOf(level);
    if (child == null) return;
    final items = _levels[level]!.items ?? const [];
    final picked = items.where((item) => item.nama == nama).firstOrNull;
    if (picked != null) {
      _load(child, picked.id);
    } else {
      setState(() {
        for (var c = child; ;) {
          _levels[c]!
            ..items = null
            ..parentId = null
            ..error = null;
          final next = _childOf(c);
          if (next == null) break;
          c = next;
        }
      });
    }
  }

  Widget _field(RegionLevel level) {
    final state = _levels[level]!;
    final label = _labelOf(level);
    final required = widget.requiredLevels.contains(level);

    if (state.error != null) {
      return _RegionError(
        label: label,
        message: state.error!,
        onRetry: () => _load(level, state.parentId, restoreChain: true),
      );
    }

    final items = state.items;
    final selected = _selected(level);
    return OpDropdown(
      // Kunci berganti saat daftar/nilai berganti, karena dropdown bawaan
      // hanya membaca nilai awal.
      key: ValueKey(
        'region-${level.name}-${state.parentId}-${items?.length}-'
        '${selected?.id}',
      ),
      label: state.loading ? '$label (memuat…)' : label,
      items: [for (final item in items ?? const <RegionItem>[]) item.nama],
      value: selected?.nama,
      required: required,
      enabled: items != null && items.isNotEmpty,
      onChanged: (value) => _onPicked(level, value),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final level in RegionLevel.values) ...[
          _field(level),
          if (level != RegionLevel.kelurahan) const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _RegionError extends StatelessWidget {
  const _RegionError({
    required this.label,
    required this.message,
    required this.onRetry,
  });

  final String label;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.error.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.cloud_off_rounded,
            size: 18,
            color: theme.colorScheme.error,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text('$label: $message', style: theme.textTheme.bodySmall),
          ),
          TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    );
  }
}

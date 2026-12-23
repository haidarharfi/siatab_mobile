import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/master_data_repository.dart';
import '../../../data/region_repository.dart' show RegionItem;
import '../intake_sungai/widgets/operator_theme.dart';

/// Field pilihan data master (Balai/WS/DAS/CAT) dengan data asli server.
/// Daftar panjang (DAS ±8.400) dibuka di lembar pencarian, bukan dropdown.
/// Nilai yang disimpan tetap nama (String); id dicari saat data dikirim.
class OpMasterPicker extends StatelessWidget {
  const OpMasterPicker({
    super.key,
    required this.label,
    required this.kind,
    required this.value,
    required this.onChanged,
    this.required = false,
    this.enabled = true,
  });

  final String label;
  final MasterKind kind;
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool required;
  final bool enabled;

  Future<void> _open(BuildContext context) async {
    final repo = context.read<MasterDataRepository>();
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _MasterSearchSheet(
        title: label,
        loader: () => repo.list(kind),
        selected: value,
      ),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return FormField<String>(
      // Key berubah saat nilai berubah supaya validator membaca nilai baru.
      key: ValueKey('$label:$value'),
      initialValue: value,
      validator: required
          ? (_) => (value == null || value!.isEmpty)
                ? '$label wajib dipilih.'
                : null
          : null,
      builder: (field) => InkWell(
        onTap: enabled ? () => _open(context) : null,
        borderRadius: BorderRadius.circular(12),
        child: InputDecorator(
          isEmpty: value == null || value!.isEmpty,
          decoration: InputDecoration(
            labelText: required ? '$label *' : label,
            errorText: field.errorText,
            suffixIcon: Icon(
              enabled ? Icons.search_rounded : Icons.lock_outline_rounded,
              size: 20,
            ),
          ),
          child: Text(
            value ?? '',
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: dark ? OpDark.textMain : const Color(0xFF10262E),
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}

class _MasterSearchSheet extends StatefulWidget {
  const _MasterSearchSheet({
    required this.title,
    required this.loader,
    required this.selected,
  });

  final String title;
  final Future<List<RegionItem>> Function() loader;
  final String? selected;

  @override
  State<_MasterSearchSheet> createState() => _MasterSearchSheetState();
}

class _MasterSearchSheetState extends State<_MasterSearchSheet> {
  late Future<List<RegionItem>> _future = widget.loader();
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * 0.8;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: height,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'Cari ${widget.title}...',
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
                onChanged: (v) => setState(() => _query = v.trim()),
              ),
            ),
            Expanded(
              child: FutureBuilder<List<RegionItem>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${snapshot.error}'),
                          TextButton(
                            onPressed: () =>
                                setState(() => _future = widget.loader()),
                            child: const Text('Coba lagi'),
                          ),
                        ],
                      ),
                    );
                  }
                  final q = _query.toLowerCase();
                  final items = [
                    for (final item in snapshot.data ?? const <RegionItem>[])
                      if (q.isEmpty || item.nama.toLowerCase().contains(q))
                        item,
                  ];
                  if (items.isEmpty) {
                    return const Center(child: Text('Tidak ditemukan.'));
                  }
                  return ListView.builder(
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final selected = item.nama == widget.selected;
                      return ListTile(
                        dense: true,
                        title: Text(item.nama),
                        trailing: selected
                            ? const Icon(Icons.check_rounded)
                            : null,
                        onTap: () => Navigator.of(context).pop(item.nama),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/app_success_overlay.dart';
import '../../../data/auth_service.dart';
import '../shared/form_design.dart';
import '../shared/operator_form_scaffold.dart';
import 'embung_form_provider.dart';
import 'steps/embung_step1_info.dart';
import 'steps/embung_step2_teknis.dart';
import 'steps/embung_step3_manfaat.dart';
import 'steps/embung_step4_konstruksi.dart';

/// Wizard PUTIH "Tambah Data Air Baku — Embung" (4 tab).
/// Chrome mengikuti desain baku (`OperatorFormScaffold`).
class EmbungFormScreen extends StatefulWidget {
  const EmbungFormScreen({super.key});

  @override
  State<EmbungFormScreen> createState() => _EmbungFormScreenState();
}

class _EmbungFormScreenState extends State<EmbungFormScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _formKeys = [for (var i = 0; i < 4; i++) GlobalKey<FormState>()];

  static const _tabs = ['Info Dasar', 'Teknis', 'Manfaat', 'Konstruksi'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  bool get _isLast => _tabController.index == 3;
  bool get _isFirst => _tabController.index == 0;

  void _lanjut() {
    if (_formKeys[_tabController.index].currentState?.validate() ?? false) {
      _tabController.animateTo(_tabController.index + 1);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lengkapi field bertanda * sebelum lanjut.'),
        ),
      );
    }
  }

  bool _validasiSemua() {
    var valid = true;
    for (final key in _formKeys) {
      if (!(key.currentState?.validate() ?? false)) valid = false;
    }
    if (!valid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Masih ada field wajib yang kosong. Periksa tiap tab.'),
        ),
      );
    }
    return valid;
  }

  Future<void> _simpan() async {
    if (!_validasiSemua()) return;
    final docs = context.read<EmbungFormProvider>().dokumenTotal;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Draft Embung tersimpan di HP ($docs berkas, belum kirim ke server).',
        ),
      ),
    );
    await showSuccessOverlay(context, message: 'Draft Embung tersimpan');
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  Future<void> _batal() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Batalkan isian?'),
        content: const Text('Progres yang sudah diisi akan hilang.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Tetap di sini'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Ya, batal'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) =>
          EmbungFormProvider(auth: context.read<AuthService>()),
      child: Builder(
        builder: (context) => OperatorFormScaffold(
          title: 'Tambah Embung',
          subtitle: 'Air Baku • Mode Operator',
          tabs: _tabs,
          tabController: _tabController,
          tabBodies: [
            OperatorStepBody(
              formKey: _formKeys[0],
              child: const EmbungStep1Info(),
            ),
            OperatorStepBody(
              formKey: _formKeys[1],
              child: const EmbungStep2Teknis(),
            ),
            OperatorStepBody(
              formKey: _formKeys[2],
              child: const EmbungStep3Manfaat(),
            ),
            OperatorStepBody(
              formKey: _formKeys[3],
              child: const EmbungStep4Konstruksi(),
            ),
          ],
          isFirst: _isFirst,
          isLast: _isLast,
          onBack: () => _tabController.animateTo(_tabController.index - 1),
          onNext: _lanjut,
          onSave: _simpan,
          onCancel: _batal,
          accent: FormDesign.embung,
          progressColor: FormDesign.progressAmber,
        ),
      ),
    );
  }
}

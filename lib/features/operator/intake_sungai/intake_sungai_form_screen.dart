import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/master_data_repository.dart';
import '../../../data/region_repository.dart';
import '../shared/submit_flow.dart';
import '../../../data/auth_service.dart';
import '../shared/form_design.dart';
import '../shared/operator_form_scaffold.dart';
import 'intake_form_provider.dart';
import 'steps/step1_info_dasar.dart';
import 'steps/step2_manfaat.dart';
import 'steps/step3_teknis.dart';
import 'steps/step4_kondisi.dart';
import 'steps/step5_lain_dokumen.dart';

/// Wizard PUTIH "Tambah Data Air Baku — Intake Sungai" (5 langkah).
/// Chrome mengikuti desain baku (`OperatorFormScaffold`).
class IntakeSungaiFormScreen extends StatefulWidget {
  const IntakeSungaiFormScreen({super.key});

  @override
  State<IntakeSungaiFormScreen> createState() => _IntakeSungaiFormScreenState();
}

class _IntakeSungaiFormScreenState extends State<IntakeSungaiFormScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _formKeys = [for (var i = 0; i < 5; i++) GlobalKey<FormState>()];

  static const _tabs = [
    'Info Dasar',
    'Manfaat',
    'Teknis',
    'Kondisi',
    'Lainnya',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _tabController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  bool get _isLast => _tabController.index == 4;
  bool get _isFirst => _tabController.index == 0;

  void _lanjut() {
    final key = _formKeys[_tabController.index];
    if (!(key.currentState?.validate() ?? false)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lengkapi field bertanda * sebelum lanjut.'),
        ),
      );
      return;
    }
    _tabController.animateTo(_tabController.index + 1);
  }

  bool _validasiSemua() {
    var valid = true;
    for (final key in _formKeys) {
      if (!(key.currentState?.validate() ?? false)) valid = false;
    }
    if (!valid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Masih ada field wajib yang kosong. Periksa tiap langkah.',
          ),
        ),
      );
    }
    return valid;
  }

  Future<void> _simpan() async {
    if (!_validasiSemua()) return;
    final form = context.read<IntakeFormProvider>();
    final master = context.read<MasterDataRepository>();
    final regions = context.read<RegionRepository>();
    await kirimKeServer(
      context,
      label: 'Intake Sungai',
      model: 'sungai',
      buildPayload: () => form.toSubmitPayload(master, regions),
    );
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
          IntakeFormProvider(auth: context.read<AuthService>()),
      child: Builder(
        builder: (context) => OperatorFormScaffold(
          title: 'Tambah Intake Sungai',
          subtitle: 'Air Baku • Mode Operator',
          tabs: _tabs,
          tabController: _tabController,
          tabBodies: [
            OperatorStepBody(
              formKey: _formKeys[0],
              child: const Step1InfoDasar(),
            ),
            OperatorStepBody(
              formKey: _formKeys[1],
              child: const Step2Manfaat(),
            ),
            OperatorStepBody(formKey: _formKeys[2], child: const Step3Teknis()),
            OperatorStepBody(
              formKey: _formKeys[3],
              child: const Step4Kondisi(),
            ),
            OperatorStepBody(
              formKey: _formKeys[4],
              child: const Step5LainDokumen(),
            ),
          ],
          isFirst: _isFirst,
          isLast: _isLast,
          onBack: () => _tabController.animateTo(_tabController.index - 1),
          onNext: _lanjut,
          onSave: _simpan,
          onCancel: _batal,
          accent: FormDesign.intakeSungai,
          progressColor: FormDesign.progressAmber,
        ),
      ),
    );
  }
}

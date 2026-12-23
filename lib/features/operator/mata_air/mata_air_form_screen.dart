import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/master_data_repository.dart';
import '../../../data/region_repository.dart';
import '../shared/submit_flow.dart';
import '../../../data/auth_service.dart';
import '../shared/form_design.dart';
import '../shared/form_validation.dart';
import '../shared/operator_form_scaffold.dart';
import 'mata_air_form_provider.dart';
import 'steps/mata_air_step1_info.dart';
import 'steps/mata_air_step2_manfaat.dart';
import 'steps/mata_air_step3_teknis.dart';
import 'steps/mata_air_step4_kondisi.dart';
import 'steps/mata_air_step5_lain.dart';

/// Wizard PUTIH "Tambah Data Air Tanah — Mata Air" (5 tab).
/// Chrome mengikuti desain baku (`OperatorFormScaffold`).
class MataAirFormScreen extends StatefulWidget {
  const MataAirFormScreen({super.key});

  @override
  State<MataAirFormScreen> createState() => _MataAirFormScreenState();
}

class _MataAirFormScreenState extends State<MataAirFormScreen>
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
    final tab = _tabController.index;
    final invalid = firstInvalidField(_formKeys[tab]);
    if (invalid != null) {
      revealInvalidField(invalid);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(invalidTabMessage(_tabs[tab], invalid))),
      );
      return;
    }
    _tabController.animateTo(tab + 1);
  }

  bool _validasiSemua() {
    for (var i = 0; i < _formKeys.length; i++) {
      final invalid = firstInvalidField(_formKeys[i]);
      if (invalid != null) {
        _tabController.animateTo(i);
        revealInvalidField(invalid);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(invalidTabMessage(_tabs[i], invalid))),
        );
        return false;
      }
    }
    return true;
  }

  Future<void> _simpan(BuildContext providerContext) async {
    final form = providerContext.read<MataAirFormProvider>();
    if (!_validasiSemua()) return;
    if (!form.dokumenMemenuhiMinimal) {
      _tabController.animateTo(_formKeys.length - 1);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Lampirkan minimal 1 file dokumentasi (mis. Aset Foto) di tab "${_tabs.last}".',
          ),
        ),
      );
      return;
    }
    final master = providerContext.read<MasterDataRepository>();
    final regions = providerContext.read<RegionRepository>();
    await kirimKeServer(
      providerContext,
      label: 'Mata Air',
      model: 'mataAir',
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
          MataAirFormProvider(auth: context.read<AuthService>()),
      child: Builder(
        builder: (context) => OperatorFormScaffold(
          title: 'Tambah Mata Air',
          subtitle: 'Air Tanah • Mode Operator',
          tabs: _tabs,
          tabController: _tabController,
          tabBodies: [
            OperatorStepBody(
              formKey: _formKeys[0],
              child: const MataAirStep1Info(),
            ),
            OperatorStepBody(
              formKey: _formKeys[1],
              child: const MataAirStep2Manfaat(),
            ),
            OperatorStepBody(
              formKey: _formKeys[2],
              child: const MataAirStep3Teknis(),
            ),
            OperatorStepBody(
              formKey: _formKeys[3],
              child: const MataAirStep4Kondisi(),
            ),
            OperatorStepBody(
              formKey: _formKeys[4],
              child: const MataAirStep5Lain(),
            ),
          ],
          isFirst: _isFirst,
          isLast: _isLast,
          onBack: () => _tabController.animateTo(_tabController.index - 1),
          onNext: _lanjut,
          onSave: () => _simpan(context),
          onCancel: _batal,
          accent: FormDesign.mataAir,
          progressColor: FormDesign.progressOrange,
        ),
      ),
    );
  }
}

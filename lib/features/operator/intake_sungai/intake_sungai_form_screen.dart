import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'intake_form_provider.dart';
import 'steps/step1_info_dasar.dart';
import 'steps/step2_manfaat.dart';
import 'steps/step3_teknis.dart';
import 'steps/step4_kondisi.dart';
import 'steps/step5_lain_dokumen.dart';
import 'widgets/operator_theme.dart';

/// Wizard gelap "Tambah Data Air Baku — Intake Sungai" (5 langkah).
/// Dibungkus tema gelap khusus form — layar admin tidak terpengaruh.
class IntakeSungaiFormScreen extends StatefulWidget {
  const IntakeSungaiFormScreen({super.key});

  @override
  State<IntakeSungaiFormScreen> createState() => _IntakeSungaiFormScreenState();
}

class _IntakeSungaiFormScreenState extends State<IntakeSungaiFormScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _formKeys = [for (var i = 0; i < 5; i++) GlobalKey<FormState>()];

  static const _tabs = ['Info Dasar', 'Manfaat', 'Teknis', 'Kondisi', 'Lainnya'];
  static const _tabIcons = [
    Icons.info_outline_rounded,
    Icons.people_outline_rounded,
    Icons.engineering_outlined,
    Icons.fact_check_outlined,
    Icons.folder_copy_outlined,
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
        const SnackBar(content: Text('Lengkapi field bertanda * sebelum lanjut.')),
      );
      return;
    }
    _tabController.animateTo(_tabController.index + 1);
  }

  void _simpan() {
    var valid = true;
    for (final key in _formKeys) {
      if (!(key.currentState?.validate() ?? false)) valid = false;
    }
    if (!valid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masih ada field wajib yang kosong. Periksa tiap langkah.')),
      );
      return;
    }
    final docs = context.read<IntakeFormProvider>().dokumenTotal;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Draft tersimpan di HP ($docs berkas, belum kirim ke server).')),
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
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Tetap di sini')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Ya, batal')),
        ],
      ),
    );
    if (confirmed == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => IntakeFormProvider(),
      child: Theme(
        data: buildOperatorTheme(),
        child: Builder(
          builder: (context) => Scaffold(
            backgroundColor: OpDark.background,
            body: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [OpDark.gradientStart, OpDark.background],
                  begin: Alignment.topCenter,
                  end: Alignment(0, 0.3),
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    _GradientHeader(
                      tabController: _tabController,
                      tabs: _tabs,
                      tabIcons: _tabIcons,
                    ),
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        physics: const NeverScrollableScrollPhysics(),
                        children: [
                          _StepBody(formKey: _formKeys[0], child: const Step1InfoDasar()),
                          _StepBody(formKey: _formKeys[1], child: const Step2Manfaat()),
                          _StepBody(formKey: _formKeys[2], child: const Step3Teknis()),
                          _StepBody(formKey: _formKeys[3], child: const Step4Kondisi()),
                          _StepBody(formKey: _formKeys[4], child: const Step5LainDokumen()),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            bottomNavigationBar: SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                decoration: BoxDecoration(
                  color: OpDark.card,
                  border: const Border(top: BorderSide(color: OpDark.border)),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 20, offset: const Offset(0, -4))],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isFirst ? _batal : () => _tabController.animateTo(_tabController.index - 1),
                        child: Text(_isFirst ? 'Batal' : 'Kembali'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [OpDark.primary, OpDark.primaryDeep],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [BoxShadow(color: OpDark.primary.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 4))],
                        ),
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            foregroundColor: const Color(0xFF06202E),
                            minimumSize: const Size.fromHeight(52),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                          ),
                          onPressed: _isLast ? _simpan : _lanjut,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(_isLast ? 'Simpan Data' : 'Lanjut'),
                              const SizedBox(width: 6),
                              Icon(_isLast ? Icons.save_outlined : Icons.arrow_forward_rounded, size: 19),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Header gradient navy→teal berisi judul, progress langkah, dan TabBar.
class _GradientHeader extends StatelessWidget {
  const _GradientHeader({
    required this.tabController,
    required this.tabs,
    required this.tabIcons,
  });

  final TabController tabController;
  final List<String> tabs;
  final List<IconData> tabIcons;

  @override
  Widget build(BuildContext context) {
    final index = tabController.index;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [OpDark.gradientStart, OpDark.primaryDeep],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
        boxShadow: [BoxShadow(color: Colors.black45, blurRadius: 18, offset: Offset(0, 6))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Tambah Intake Sungai',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white)),
                    Text(
                      'Air Baku • Mode Operator',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: Colors.white70),
                    ),
                  ],
                ),
              ),
              Container(
                margin: const EdgeInsets.only(right: 14),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Langkah ${index + 1}/5',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: (index + 1) / 5,
                minHeight: 6,
                backgroundColor: Colors.white.withValues(alpha: 0.2),
                valueColor: const AlwaysStoppedAnimation(OpDark.accent),
              ),
            ),
          ),
          const SizedBox(height: 6),
          TabBar(
            controller: tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            dividerColor: Colors.transparent,
            indicator: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            indicatorPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            tabs: [
              for (var i = 0; i < tabs.length; i++)
                Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: i <= index ? OpDark.accent : Colors.white.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: i < index
                            ? const Icon(Icons.check_rounded, size: 13, color: Color(0xFF06202E))
                            : Text(
                                '${i + 1}',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF06202E)),
                              ),
                      ),
                      const SizedBox(width: 7),
                      Text(tabs[i]),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}

class _StepBody extends StatelessWidget {
  const _StepBody({required this.formKey, required this.child});

  final GlobalKey<FormState> formKey;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [child],
      ),
    );
  }
}

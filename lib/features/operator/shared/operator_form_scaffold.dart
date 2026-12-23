import 'package:flutter/material.dart';

import 'form_design.dart';

/// Chrome baku form putih operator (acuan: `desain_form_operator.md` §2):
/// AppBar putih + badge langkah + progress + TabBar bernomor +
/// bottom bar 2 tombol ([Batal/Kembali] + [Lanjut/Simpan]).
///
/// Warna dibedakan per form via [accent] + [progressColor], struktur identik.
class OperatorFormScaffold extends StatelessWidget {
  const OperatorFormScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.tabs,
    required this.tabController,
    required this.tabBodies,
    required this.isFirst,
    required this.isLast,
    required this.onBack,
    required this.onNext,
    required this.onSave,
    required this.onCancel,
    this.accent = FormDesign.primary,
    this.progressColor = FormDesign.progressAmber,
  });

  final String title;
  final String subtitle;
  final List<String> tabs;
  final TabController tabController;
  final List<Widget> tabBodies;
  final bool isFirst;
  final bool isLast;
  final VoidCallback onBack;
  final VoidCallback onNext;
  final VoidCallback onSave;
  final VoidCallback onCancel;
  final Color accent;
  final Color progressColor;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FormDesign.scaffold,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: FormDesign.ink,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 17)),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: FormDesign.muted,
              ),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 14),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Langkah ${tabController.index + 1}/${tabs.length}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: accent,
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(86),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (tabController.index + 1) / tabs.length,
                    minHeight: 6,
                    backgroundColor: FormDesign.line,
                    valueColor: AlwaysStoppedAnimation(progressColor),
                  ),
                ),
              ),
              TabBar(
                controller: tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                labelColor: accent,
                unselectedLabelColor: FormDesign.muted,
                indicatorColor: accent,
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
                              color: i <= tabController.index
                                  ? accent
                                  : FormDesign.line,
                              shape: BoxShape.circle,
                            ),
                            child: i < tabController.index
                                ? const Icon(
                                    Icons.check_rounded,
                                    size: 13,
                                    color: Colors.white,
                                  )
                                : Text(
                                    '${i + 1}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: i == tabController.index
                                          ? Colors.white
                                          : FormDesign.muted,
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 7),
                          Text(tabs[i]),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      body: AnimatedBuilder(
        animation: tabController,
        builder: (context, _) =>
            IndexedStack(index: tabController.index, children: tabBodies),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 20,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: isFirst ? onCancel : onBack,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    padding: EdgeInsets.zero,
                  ),
                  child: Text(
                    isFirst ? 'Batal' : 'Kembali',
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: isLast ? onSave : onNext,
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    minimumSize: const Size(0, 52),
                    padding: EdgeInsets.zero,
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(isLast ? 'Kirim' : 'Lanjut'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pembungkus body tiap tab: `Form` + `ListView` dengan padding baku.
class OperatorStepBody extends StatelessWidget {
  const OperatorStepBody({
    super.key,
    required this.formKey,
    required this.child,
  });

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

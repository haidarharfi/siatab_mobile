import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siatab_mobile/features/operator/intake_sungai/operator_doc.dart';
import 'package:siatab_mobile/features/operator/shared/dokumen_mixin.dart';
import 'package:siatab_mobile/features/operator/shared/operator_form_scaffold.dart';

class _FormScaffoldHost extends StatefulWidget {
  const _FormScaffoldHost({required this.firstKey, required this.secondKey});

  final GlobalKey<FormState> firstKey;
  final GlobalKey<FormState> secondKey;

  @override
  State<_FormScaffoldHost> createState() => _FormScaffoldHostState();
}

class _FormScaffoldHostState extends State<_FormScaffoldHost>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Widget _form(GlobalKey<FormState> key, String label) {
    return OperatorStepBody(
      formKey: key,
      child: TextFormField(
        decoration: InputDecoration(labelText: label),
        validator: (value) =>
            (value == null || value.isEmpty) ? 'Wajib diisi' : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OperatorFormScaffold(
      title: 'Tes Form',
      subtitle: 'Validasi lintas tab',
      tabs: const ['Tab 1', 'Tab 2'],
      tabController: _tabController,
      tabBodies: [
        _form(widget.firstKey, 'Field 1'),
        _form(widget.secondKey, 'Field 2'),
      ],
      isFirst: _tabController.index == 0,
      isLast: _tabController.index == 1,
      onBack: () {},
      onNext: () => _tabController.animateTo(1),
      onSave: () {},
      onCancel: () {},
    );
  }
}

class _DocHost extends ChangeNotifier with DokumenMixin {
  @override
  double? get latNum => null;

  @override
  double? get lngNum => null;
}

void main() {
  testWidgets('semua Form tab tetap ter-mount dan bisa divalidasi', (
    tester,
  ) async {
    final firstKey = GlobalKey<FormState>();
    final secondKey = GlobalKey<FormState>();

    await tester.pumpWidget(
      MaterialApp(
        home: _FormScaffoldHost(firstKey: firstKey, secondKey: secondKey),
      ),
    );

    expect(firstKey.currentState, isNotNull);
    expect(secondKey.currentState, isNotNull);
    expect(firstKey.currentState!.validate(), isFalse);
    expect(secondKey.currentState!.validate(), isFalse);

    await tester.tap(find.text('Tab 2'));
    await tester.pumpAndSettle();

    expect(firstKey.currentState, isNotNull);
    expect(secondKey.currentState, isNotNull);
  });

  test('minimal 1 berkas dokumentasi lintas kategori', () {
    final host = _DocHost();

    expect(host.dokumenTotal, 0);
    expect(host.dokumenMemenuhiMinimal, isFalse);

    host.dokumen['Aset Foto']!.add(
      OperatorDoc(
        id: '1',
        nama: 'foto.jpg',
        path: '/tmp/foto.jpg',
        waktu: DateTime(2026, 12, 17),
        isImage: true,
      ),
    );

    expect(host.dokumenTotal, 1);
    expect(host.dokumenMemenuhiMinimal, isTrue);
    expect(host.dokumen['Aset Video'], isEmpty);

    host.clearDokumen();
    expect(host.dokumenMemenuhiMinimal, isFalse);
  });
}

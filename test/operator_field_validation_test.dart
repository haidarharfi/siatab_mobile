import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siatab_mobile/features/operator/intake_sungai/widgets/op_fields.dart';
import 'package:siatab_mobile/features/operator/shared/form_validation.dart';

void main() {
  testWidgets(
    'validasi wajib menyebut nama field dan mengembalikan field pertama',
    (tester) async {
      final formKey = GlobalKey<FormState>();
      final controller = TextEditingController();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  children: [
                    OpTextField(
                      label: 'Keterangan Operasi',
                      controller: controller,
                      required: true,
                      maxLines: 3,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Keterangan Operasi *'), findsOneWidget);

      final invalid = firstInvalidField(formKey);
      expect(invalid, isNotNull);
      expect(invalid!.message, 'Keterangan Operasi wajib diisi.');
      expect(
        invalidTabMessage('Info Dasar', invalid),
        contains('Keterangan Operasi'),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      controller.text = '-';
      formKey.currentState!.validate();
      await tester.pump();
      expect(firstInvalidField(formKey), isNull);

      controller.dispose();
    },
  );
}

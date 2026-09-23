import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:siatab_mobile/main.dart';

void main() {
  testWidgets('SIATAB app shows login screen when not authenticated', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const SiatabApp());
    await tester.pumpAndSettle();

    expect(find.text('SIATAB'), findsOneWidget);
    expect(find.text('Username / Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
  });
}

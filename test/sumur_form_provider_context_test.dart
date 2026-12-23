import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:siatab_mobile/data/auth_service.dart';
import 'package:siatab_mobile/data/region_repository.dart';
import 'package:siatab_mobile/data/public_map_token_service.dart';
import 'package:siatab_mobile/features/operator/sumur/sumur_form_screen.dart';

class _FakeRegionRepository extends RegionRepository {
  _FakeRegionRepository() : super(PublicMapTokenService());

  @override
  Future<List<RegionItem>> list(RegionLevel level, {int? parentId}) async {
    return const [];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Kirim pada SumurFormScreen membaca provider dari context yang benar',
    (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('flutter.baseflow.com/geolocator'),
            (call) async => false,
          );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthService>(create: (_) => AuthService()),
            Provider<RegionRepository>(create: (_) => _FakeRegionRepository()),
          ],
          child: const MaterialApp(home: SumurFormScreen()),
        ),
      );

      await tester.tap(find.text('Lainnya'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Kirim'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.text('Tab "Info Dasar" belum lengkap: Kode Sumur wajib diisi.'),
        findsOneWidget,
      );
      expect(find.text('Keterangan Operasi *'), findsOneWidget);
    },
  );
}

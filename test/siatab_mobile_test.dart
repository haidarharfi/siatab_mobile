import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:siatab_mobile/data/auth_service.dart';
import 'package:siatab_mobile/features/account/account_screen.dart';
import 'package:siatab_mobile/features/auth/login_screen.dart';
import 'package:siatab_mobile/features/splash/splash_screen.dart';
import 'package:siatab_mobile/models/gems.dart';
import 'package:siatab_mobile/models/water_asset.dart';

void main() {
  testWidgets('guest account shows public mode and login entry point', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final auth = AuthService();
    await auth.restoreSession();

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthService>.value(
        value: auth,
        child: const MaterialApp(home: AccountScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mode Publik'), findsOneWidget);
    expect(find.text('Masuk ke Akun'), findsOneWidget);
  });

  test('WaterAsset uses public region and balai names', () {
    final asset = WaterAsset.fromMataAir({
      'id': 331,
      'nama_objek': 'Mata Air Guyangan',
      'lat': '-8.78117',
      'lng': '115.517938',
      'status_operasi': 'Operasi',
      'manfaat_debit': '45',
      'nm_balai': 'BWS BALI PENIDA',
      'nm_provinsi': 'BALI',
      'nm_kota': 'KAB. KLUNGKUNG',
      'nm_kecamatan': 'NUSA PENIDA',
      'nm_kelurahan': 'BATUKANDIK',
    });

    expect(asset.balai, 'BWS BALI PENIDA');
    expect(asset.provinsi, 'BALI');
    expect(asset.kota, 'KAB. KLUNGKUNG');
    expect(asset.alamat, contains('NUSA PENIDA'));
  });

  testWidgets('SplashScreen animates water ripples and disposes cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byKey(const Key('splash_screen')), findsOneWidget);
    expect(find.byKey(const Key('logo_siatab_splash')), findsOneWidget);
    expect(find.text('MEMUAT SISTEM'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('LoginScreen uses Username / Email label and opens help dialog', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final auth = AuthService();
    await auth.restoreSession();

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthService>.value(
        value: auth,
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('logo_siatab')), findsOneWidget);
    expect(find.text('Username / Email'), findsOneWidget);
    expect(find.text('Masukkan username atau email'), findsOneWidget);
    expect(find.textContaining('NIP'), findsNothing);

    await tester.ensureVisible(find.text('Lupa Kata Sandi?'));
    await tester.tap(find.text('Lupa Kata Sandi?'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Lupa Kata Sandi'), findsOneWidget);

    await tester.tap(find.text('Tutup'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  _gemsModelTests();
}

void _gemsModelTests() {
  test('GemsWell derives sensors, live state, and valid water quality', () {
    final well = GemsWell(
      kodeIntegrasi: '06.21.27190013946',
      name: 'AGLR BATUPLAT 1 2025',
      hasAglr: true,
      hasWaterQuality: true,
      aglrLevel: 10.75,
      aglrTimestamp: DateTime(2026, 12, 8, 15, 35),
      waterQuality: const {'ph': 7.2, 'turbidity': -999, 'tds': null},
      waterQualityTimestamp: DateTime(2026, 12, 8, 15, 30),
    );

    expect(well.sensors, [GemsSensorType.aglr, GemsSensorType.waterQuality]);
    expect(well.hasValidCoordinates, isFalse);
    expect(
      well.liveStateAt(DateTime(2026, 12, 8, 15, 42)),
      GemsLiveState.online,
    );
    expect(well.liveStateAt(DateTime(2026, 12, 8, 18)), GemsLiveState.stale);
    expect(well.liveStateAt(DateTime(2026, 12, 10)), GemsLiveState.offline);
    expect(well.validWaterQuality, {'ph': 7.2});
    expect(well.sensorSummary, 'AGLR 10.75 m • WQ 1 parameter');
  });

  test('parseGemsDate and parseGemsDouble handle API formats', () {
    expect(parseGemsDate('2026-12-08 15:35:00'), DateTime(2026, 12, 8, 15, 35));
    expect(parseGemsDouble('-999'), -999);
    expect(parseGemsDouble('10,75'), 10.75);
    expect(isValidGemsValue(-999), isFalse);
  });
}

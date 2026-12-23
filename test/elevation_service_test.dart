import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:siatab_mobile/data/elevation_service.dart';

void main() {
  const point = LatLng(-7.25, 110.4);

  group('ElevationService', () {
    test('memakai Open-Meteo sebagai penyedia utama', () async {
      final requests = <Uri>[];
      final client = MockClient((request) async {
        requests.add(request.url);
        return http.Response(
          jsonEncode({
            'elevation': [572.0],
          }),
          200,
        );
      });
      final service = ElevationService(httpClient: client);

      final result = await service.fetchElevation(point);

      expect(result, 572.0);
      expect(requests, hasLength(1));
      expect(requests.single.host, 'api.open-meteo.com');
      expect(requests.single.path, '/v1/elevation');
      expect(requests.single.queryParameters['latitude'], '-7.25');
      expect(requests.single.queryParameters['longitude'], '110.4');
    });

    test('fallback ke Open-Elevation bila Open-Meteo gagal', () async {
      final hosts = <String>[];
      final client = MockClient((request) async {
        hosts.add(request.url.host);
        if (request.url.host == 'api.open-meteo.com') {
          return http.Response('temporarily unavailable', 503);
        }
        expect(request.url.queryParameters['locations'], '-7.25,110.4');
        return http.Response(
          jsonEncode({
            'results': [
              {'elevation': 500},
            ],
          }),
          200,
        );
      });
      final service = ElevationService(httpClient: client);

      final result = await service.fetchElevation(point);

      expect(result, 500.0);
      expect(hosts, ['api.open-meteo.com', 'api.open-elevation.com']);
    });

    test(
      'melempar ElevationException berisi kedua penyedia bila gagal',
      () async {
        final client = MockClient((_) async => http.Response('down', 503));
        final service = ElevationService(httpClient: client);

        await expectLater(
          service.fetchElevation(point),
          throwsA(
            isA<ElevationException>().having(
              (error) => error.message,
              'message',
              allOf(
                contains('Open-Meteo membalas HTTP 503'),
                contains('Open-Elevation membalas HTTP 503'),
              ),
            ),
          ),
        );
      },
    );

    test('menolak format respons yang tidak dikenal', () async {
      final client = MockClient((request) async {
        if (request.url.host == 'api.open-meteo.com') {
          return http.Response('{}', 200);
        }
        return http.Response(jsonEncode({'results': []}), 200);
      });
      final service = ElevationService(httpClient: client);

      await expectLater(
        service.fetchElevation(point),
        throwsA(
          isA<ElevationException>().having(
            (error) => error.message,
            'message',
            allOf(
              contains('Format data Open-Meteo tidak dikenal'),
              contains('Format data Open-Elevation tidak dikenal'),
            ),
          ),
        ),
      );
    });
  });
}

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/nearby_resource_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('fetches nearby resources and sorts them by distance', () async {
    late String query;
    final service = NearbyResourceService(
      client: MockClient((request) async {
        query = request.bodyFields['data']!;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'elements': [
                {
                  'type': 'way',
                  'id': 2,
                  'center': {'lat': 23.01, 'lon': 120.0},
                  'tags': {'amenity': 'fire_station', 'name': '消防分隊'},
                },
                {
                  'type': 'node',
                  'id': 1,
                  'lat': 23.001,
                  'lon': 120.0,
                  'tags': {'amenity': 'clinic', 'name:zh': '山區診所'},
                },
                {
                  'type': 'node',
                  'id': 3,
                  'lat': 23.002,
                  'lon': 120.0,
                  'tags': {'amenity': 'cafe', 'name': '不相關地點'},
                },
              ],
            }),
          ),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(service.close);

    final resources = await service.fetch(latitude: 23, longitude: 120);

    expect(query, contains('around:15000,23.0,120.0'));
    expect(resources, hasLength(2));
    expect(resources.first.name, '山區診所');
    expect(resources.first.kind, NearbyResourceKind.medical);
    expect(resources.first.id, 'node/1');
    expect(resources.last.name, '消防分隊');
    expect(resources.last.kind, NearbyResourceKind.fire);
  });

  test('reports an unavailable Overpass response', () async {
    final service = NearbyResourceService(
      client: MockClient((_) async => http.Response('unavailable', 503)),
    );
    addTearDown(service.close);

    await expectLater(
      service.fetch(latitude: 30.567, longitude: 111.123),
      throwsA(
        isA<NearbyResourceException>().having(
          (error) => error.message,
          'message',
          contains('HTTP 503'),
        ),
      ),
    );
  });

  test('falls back to the secondary endpoint after a rate limit', () async {
    final requestedHosts = <String>[];
    final service = NearbyResourceService(
      client: MockClient((request) async {
        requestedHosts.add(request.url.host);
        if (requestedHosts.length == 1) {
          return http.Response('rate limited', 429);
        }
        return http.Response('{"elements":[]}', 200);
      }),
    );
    addTearDown(service.close);

    final resources = await service.fetch(latitude: 46.789, longitude: 12.345);

    expect(resources, isEmpty);
    expect(requestedHosts, ['overpass.private.coffee', 'overpass-api.de']);
  });

  test('reuses recent results for nearby coordinates', () async {
    var requestCount = 0;
    final service = NearbyResourceService(
      client: MockClient((_) async {
        requestCount++;
        return http.Response('{"elements":[]}', 200);
      }),
    );
    addTearDown(service.close);

    await service.fetch(latitude: 46.781, longitude: 12.341);
    await service.fetch(latitude: 46.784, longitude: 12.344);

    expect(requestCount, 1);
  });
}

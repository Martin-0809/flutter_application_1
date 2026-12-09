import 'dart:async';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

enum NearbyResourceKind {
  medical,
  police,
  fire,
  rescue,
  shelter,
  water;

  String get label => switch (this) {
    medical => '醫療',
    police => '警察',
    fire => '消防',
    rescue => '山難救援',
    shelter => '山屋／避難',
    water => '飲用水',
  };
}

class NearbyResource {
  const NearbyResource({
    required this.id,
    required this.name,
    required this.kind,
    required this.latitude,
    required this.longitude,
    required this.distanceMeters,
  });

  final String id;
  final String name;
  final NearbyResourceKind kind;
  final double latitude;
  final double longitude;
  final double distanceMeters;

  NearbyResource copyWith({double? distanceMeters}) => NearbyResource(
    id: id,
    name: name,
    kind: kind,
    latitude: latitude,
    longitude: longitude,
    distanceMeters: distanceMeters ?? this.distanceMeters,
  );
}

class NearbyResourceException implements Exception {
  const NearbyResourceException(this.message);

  final String message;

  @override
  String toString() => message;
}

class NearbyResourceService {
  NearbyResourceService({http.Client? client})
    : _client = client ?? http.Client();

  static const _endpoints = [
    'https://overpass.private.coffee/api/interpreter',
    'https://overpass-api.de/api/interpreter',
  ];
  static const searchRadiusMeters = 15000;
  static const _cacheDuration = Duration(minutes: 10);
  static final Map<String, _CachedResources> _cache = {};

  final http.Client _client;

  Future<List<NearbyResource>> fetch({
    required double latitude,
    required double longitude,
  }) async {
    final cacheKey =
        '${latitude.toStringAsFixed(2)},${longitude.toStringAsFixed(2)}';
    final cached = _cache[cacheKey];
    if (cached != null &&
        DateTime.now().difference(cached.fetchedAt) < _cacheDuration) {
      return _updateDistances(cached.resources, latitude, longitude);
    }

    final query =
        '''
[out:json][timeout:25];
(
  nwr(around:$searchRadiusMeters,$latitude,$longitude)[amenity~"^(hospital|clinic|doctors|pharmacy|police|fire_station|shelter|drinking_water)\$"];
  nwr(around:$searchRadiusMeters,$latitude,$longitude)[emergency~"^(mountain_rescue|ambulance_station|lifeguard)\$"];
  nwr(around:$searchRadiusMeters,$latitude,$longitude)[tourism~"^(alpine_hut|wilderness_hut)\$"];
  nwr(around:$searchRadiusMeters,$latitude,$longitude)[highway=emergency_access_point];
);
out center tags;
''';

    final errors = <String>[];
    for (final endpoint in _endpoints) {
      late final http.Response response;
      try {
        response = await _client
            .post(
              Uri.parse(endpoint),
              headers: const {'Accept': 'application/json'},
              body: {'data': query},
            )
            .timeout(const Duration(seconds: 30));
      } on http.ClientException catch (error) {
        errors.add('無法連線至附近資源服務：${error.message}');
        continue;
      } on TimeoutException {
        errors.add('查詢附近資源逾時');
        continue;
      }

      if (response.statusCode != 200) {
        final message = '附近資源服務暫時無法使用（HTTP ${response.statusCode}）';
        if (response.statusCode == 429 || response.statusCode >= 500) {
          errors.add(message);
          continue;
        }
        throw NearbyResourceException(message);
      }

      try {
        final resources = _parseResponse(response, latitude, longitude);
        _cache[cacheKey] = _CachedResources(resources, DateTime.now());
        return resources;
      } on NearbyResourceException catch (error) {
        errors.add(error.message);
      }
    }

    throw NearbyResourceException('${errors.join('；')}，請稍後重試');
  }

  void close() => _client.close();

  List<NearbyResource> _parseResponse(
    http.Response response,
    double latitude,
    double longitude,
  ) {
    late final Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw const NearbyResourceException('附近資源服務回傳了無法讀取的資料');
    }

    if (decoded is! Map<String, dynamic> || decoded['elements'] is! List) {
      throw const NearbyResourceException('附近資源服務回傳的資料格式不正確');
    }

    final resources = <NearbyResource>[];
    for (final value in decoded['elements'] as List) {
      if (value is! Map<String, dynamic>) continue;
      final tags = value['tags'];
      if (tags is! Map<String, dynamic>) continue;

      final kind = _kindFor(tags);
      if (kind == null) continue;

      final center = value['center'];
      final coordinates = center is Map<String, dynamic> ? center : value;
      final lat = coordinates['lat'];
      final lon = coordinates['lon'];
      final id = value['id'];
      if (lat is! num || lon is! num || id == null) continue;

      final resourceLatitude = lat.toDouble();
      final resourceLongitude = lon.toDouble();
      final distance = Geolocator.distanceBetween(
        latitude,
        longitude,
        resourceLatitude,
        resourceLongitude,
      );
      final localizedName = tags['name:zh'];
      final name = localizedName is String && localizedName.isNotEmpty
          ? localizedName
          : tags['name'] is String && (tags['name'] as String).isNotEmpty
          ? tags['name'] as String
          : _fallbackName(kind, tags);

      resources.add(
        NearbyResource(
          id: '${value['type'] ?? 'element'}/$id',
          name: name,
          kind: kind,
          latitude: resourceLatitude,
          longitude: resourceLongitude,
          distanceMeters: distance,
        ),
      );
    }

    resources.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    return resources;
  }

  List<NearbyResource> _updateDistances(
    List<NearbyResource> resources,
    double latitude,
    double longitude,
  ) {
    final updated =
        resources
            .map(
              (resource) => resource.copyWith(
                distanceMeters: Geolocator.distanceBetween(
                  latitude,
                  longitude,
                  resource.latitude,
                  resource.longitude,
                ),
              ),
            )
            .toList()
          ..sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    return updated;
  }

  NearbyResourceKind? _kindFor(Map<String, dynamic> tags) {
    final amenity = tags['amenity'];
    if (amenity == 'hospital' ||
        amenity == 'clinic' ||
        amenity == 'doctors' ||
        amenity == 'pharmacy') {
      return NearbyResourceKind.medical;
    }
    if (amenity == 'police') return NearbyResourceKind.police;
    if (amenity == 'fire_station') return NearbyResourceKind.fire;
    if (amenity == 'drinking_water') return NearbyResourceKind.water;
    if (amenity == 'shelter' ||
        tags['tourism'] == 'alpine_hut' ||
        tags['tourism'] == 'wilderness_hut') {
      return NearbyResourceKind.shelter;
    }
    if (tags['emergency'] == 'mountain_rescue' ||
        tags['emergency'] == 'ambulance_station' ||
        tags['emergency'] == 'lifeguard' ||
        tags['highway'] == 'emergency_access_point') {
      return NearbyResourceKind.rescue;
    }
    return null;
  }

  String _fallbackName(NearbyResourceKind kind, Map<String, dynamic> tags) {
    final amenity = tags['amenity'];
    if (amenity == 'hospital') return '醫院';
    if (amenity == 'clinic') return '診所';
    if (amenity == 'doctors') return '診療所';
    if (amenity == 'pharmacy') return '藥局';
    if (amenity == 'police') return '警察局';
    if (amenity == 'fire_station') return '消防隊';
    if (amenity == 'drinking_water') return '飲用水';
    if (tags['tourism'] == 'alpine_hut' ||
        tags['tourism'] == 'wilderness_hut') {
      return '山屋';
    }
    return switch (kind) {
      NearbyResourceKind.medical => '醫療資源',
      NearbyResourceKind.police => '警察單位',
      NearbyResourceKind.fire => '消防單位',
      NearbyResourceKind.rescue => '緊急救援點',
      NearbyResourceKind.shelter => '避難所',
      NearbyResourceKind.water => '飲用水',
    };
  }
}

class _CachedResources {
  const _CachedResources(this.resources, this.fetchedAt);

  final List<NearbyResource> resources;
  final DateTime fetchedAt;
}

// lib/data/datasources/remote/osm_mosque_datasource.dart
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/utils/prayer_times_calculator.dart';
import '../../models/mosque_model.dart';

class OsmMosqueDataSource {
  static const _overpassMirrors = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
    'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
  ];

  static const _cacheKey = 'osm_cached_mosques_v1';
  static const _cacheMetaKey = 'osm_cached_meta_v1';

  /// Fetches real existing mosques around [lat], [lng] from OpenStreetMap.
  /// Automatically expands radius if nothing is found nearby, tries mirror
  /// endpoints on failure, and caches results locally for offline use.
  static Future<List<MosqueModel>> fetchNearbyMosques({
    required double lat,
    required double lng,
    int radiusMeters = 3000,
  }) async {
    var mosques = await _queryOverpassWithMirrors(
      lat: lat,
      lng: lng,
      radiusMeters: radiusMeters,
    );

    // Auto-expand search radius in sparse/rural areas
    if (mosques.isEmpty && radiusMeters < 6000) {
      mosques = await _queryOverpassWithMirrors(
        lat: lat,
        lng: lng,
        radiusMeters: 6000,
      );
    }

    if (mosques.isNotEmpty) {
      await _saveToCache(lat: lat, lng: lng, mosques: mosques);
      return mosques;
    }

    // Network failed or offline: return cached mosques with updated distances
    return loadCachedMosques(userLat: lat, userLng: lng);
  }

  static Future<List<MosqueModel>> _queryOverpassWithMirrors({
    required double lat,
    required double lng,
    required int radiusMeters,
  }) async {
    final query = '''
[out:json][timeout:15];
(
  node["amenity"="place_of_worship"]["religion"="muslim"](around:$radiusMeters,$lat,$lng);
  way["amenity"="place_of_worship"]["religion"="muslim"](around:$radiusMeters,$lat,$lng);
  relation["amenity"="place_of_worship"]["religion"="muslim"](around:$radiusMeters,$lat,$lng);
  node["building"="mosque"](around:$radiusMeters,$lat,$lng);
  way["building"="mosque"](around:$radiusMeters,$lat,$lng);
  node["amenity"="place_of_worship"]["name"~"مسجد|جامع|زاوية|mosque|masjid",i](around:$radiusMeters,$lat,$lng);
  way["amenity"="place_of_worship"]["name"~"مسجد|جامع|زاوية|mosque|masjid",i](around:$radiusMeters,$lat,$lng);
);
out center 80;
''';

    for (final endpoint in _overpassMirrors) {
      try {
        final response = await http
            .post(
              Uri.parse(endpoint),
              headers: {
                'Content-Type': 'application/x-www-form-urlencoded',
                'User-Agent': 'MosqueFinderApp/1.3.0',
              },
              body: {'data': query},
            )
            .timeout(const Duration(seconds: 14));

        if (response.statusCode != 200) continue;

        final decoded = jsonDecode(utf8.decode(response.bodyBytes))
            as Map<String, dynamic>;
        final elements = decoded['elements'] as List<dynamic>? ?? const [];
        return _parseElements(elements, lat, lng);
      } catch (e) {
        debugPrint('OSM Overpass ($endpoint) error: $e');
      }
    }
    return const [];
  }

  static List<MosqueModel> _parseElements(
    List<dynamic> elements,
    double userLat,
    double userLng,
  ) {
    final results = <MosqueModel>[];
    final seenIds = <String>{};

    for (final raw in elements) {
      final el = raw as Map<String, dynamic>;
      final id = 'osm_${el['id']}';
      if (!seenIds.add(id)) continue;

      final tags = el['tags'] as Map<String, dynamic>? ?? const {};
      final double? mLat = (el['lat'] as num?)?.toDouble() ??
          (el['center']?['lat'] as num?)?.toDouble();
      final double? mLng = (el['lon'] as num?)?.toDouble() ??
          (el['center']?['lon'] as num?)?.toDouble();
      if (mLat == null || mLng == null) continue;

      final nameAr = _firstNonEmpty([
            tags['name:ar'] as String?,
            tags['name'] as String?,
            tags['alt_name:ar'] as String?,
          ]) ??
          'مسجد';
      final nameEn = _firstNonEmpty([
            tags['name:en'] as String?,
            tags['name'] as String?,
          ]) ??
          'Mosque';

      final street = tags['addr:street'] as String?;
      final suburb = _firstNonEmpty([
        tags['addr:suburb'] as String?,
        tags['addr:neighbourhood'] as String?,
        tags['addr:district'] as String?,
        tags['addr:city'] as String?,
      ]);
      final addressParts = [
        if (street != null && street.trim().isNotEmpty) street.trim(),
        if (suburb != null && suburb.trim().isNotEmpty) suburb.trim(),
      ];
      final address = addressParts.isNotEmpty
          ? addressParts.join('، ')
          : 'مسجد مسجل على الخريطة';

      final distance = MosqueModel.calculateDistanceMeters(
        userLat,
        userLng,
        mLat,
        mLng,
      );

      final phone = _firstNonEmpty([
        tags['phone'] as String?,
        tags['contact:phone'] as String?,
      ]);

      final prayerTimes = PrayerTimesCalculator.calculate(
        lat: mLat,
        lng: mLng,
      );
      final iqamaTimes = PrayerTimesCalculator.calculateIqama(
        lat: mLat,
        lng: mLng,
      );

      results.add(
        MosqueModel(
          id: id,
          nameAr: nameAr,
          nameEn: nameEn,
          neighborhood: suburb ?? 'قريب منك',
          address: address,
          distance: distance,
          latitude: mLat,
          longitude: mLng,
          status: MosqueStatus.verified,
          source: MosqueSource.mapPlace,
          phone: phone,
          facilities: MosqueFacilities(
            womenPrayerArea:
                tags['female'] == 'yes' || tags['women'] == 'yes',
            wuduFacilities: tags['ablution'] != 'no',
            parking: tags['parking'] == 'yes' ||
                tags['amenity:parking'] == 'yes',
            wheelchairAccess: tags['wheelchair'] == 'yes',
            airConditioning: tags['air_conditioning'] == 'yes',
          ),
          prayerTimes: prayerTimes,
          iqamaTimes: iqamaTimes,
          description: _firstNonEmpty([
                tags['description:ar'] as String?,
                tags['description'] as String?,
              ]) ??
              'مسجد حقيقي مسجل في بيانات الخرائط العالمية (OpenStreetMap).',
        ),
      );
    }

    results.sort((a, b) => a.distance.compareTo(b.distance));
    return results;
  }

  static String? _firstNonEmpty(List<String?> candidates) {
    for (final c in candidates) {
      if (c != null && c.trim().isNotEmpty) return c.trim();
    }
    return null;
  }

  static Future<void> _saveToCache({
    required double lat,
    required double lng,
    required List<MosqueModel> mosques,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        mosques.take(80).map((m) => m.toCacheJson()).toList(),
      );
      await prefs.setString(_cacheKey, encoded);
      await prefs.setString(
        _cacheMetaKey,
        jsonEncode({
          'lat': lat,
          'lng': lng,
          'savedAt': DateTime.now().toIso8601String(),
        }),
      );
    } catch (e) {
      debugPrint('OSM cache save error: $e');
    }
  }

  /// Loads cached OSM mosques and recalculates distance from [userLat], [userLng].
  static Future<List<MosqueModel>> loadCachedMosques({
    required double userLat,
    required double userLng,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null || raw.isEmpty) return const [];

      final list = jsonDecode(raw) as List<dynamic>;
      final mosques = list
          .map((item) => MosqueModel.fromCacheJson(
                item as Map<String, dynamic>,
                userLat: userLat,
                userLng: userLng,
              ))
          .toList()
        ..sort((a, b) => a.distance.compareTo(b.distance));
      return mosques;
    } catch (e) {
      debugPrint('OSM cache load error: $e');
      return const [];
    }
  }
}

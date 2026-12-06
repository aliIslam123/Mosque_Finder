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

  /// Fetches real existing mosques around [lat], [lng] from BOTH:
  /// 1. Fast Photon POI search (returns in ~1s)
  /// 2. OpenStreetMap Overpass API (comprehensive tags)
  /// Merges, deduplicates, computes real prayer times, and caches locally.
  static Future<List<MosqueModel>> fetchNearbyMosques({
    required double lat,
    required double lng,
    int radiusMeters = 3500,
  }) async {
    final results = await Future.wait([
      _queryOverpassWithMirrors(
        lat: lat,
        lng: lng,
        radiusMeters: radiusMeters,
      ),
      _queryPhotonNearby(
        lat: lat,
        lng: lng,
        maxRadiusMeters: radiusMeters * 2,
      ),
    ]);

    final overpassList = results[0];
    final photonList = results[1];

    // Merge Overpass (richer tags) + Photon (fast & catches unlabeled/partial tags)
    final merged = List<MosqueModel>.from(overpassList);
    for (final pMosque in photonList) {
      final isDuplicate = merged.any((existing) =>
          MosqueModel.calculateDistanceMeters(
            existing.latitude,
            existing.longitude,
            pMosque.latitude,
            pMosque.longitude,
          ) <
          30);
      if (!isDuplicate) {
        merged.add(pMosque);
      }
    }

    // Auto-expand Overpass if combined result is still sparse
    if (merged.length < 3 && radiusMeters < 6000) {
      final expanded = await _queryOverpassWithMirrors(
        lat: lat,
        lng: lng,
        radiusMeters: 6000,
      );
      for (final m in expanded) {
        final isDuplicate = merged.any((existing) =>
            MosqueModel.calculateDistanceMeters(
              existing.latitude,
              existing.longitude,
              m.latitude,
              m.longitude,
            ) <
            30);
        if (!isDuplicate) {
          merged.add(m);
        }
      }
    }

    merged.sort((a, b) => a.distance.compareTo(b.distance));

    if (merged.isNotEmpty) {
      await _saveToCache(lat: lat, lng: lng, mosques: merged);
      return merged;
    }

    // Network failed or offline: return cached mosques with updated distances
    return loadCachedMosques(userLat: lat, userLng: lng);
  }

  /// Fast POI search via Photon (Komoot) — responds in ~1s with real mosques.
  static Future<List<MosqueModel>> _queryPhotonNearby({
    required double lat,
    required double lng,
    required int maxRadiusMeters,
  }) async {
    const queries = ['مسجد', 'جامع', 'mosque'];
    final collected = <MosqueModel>[];
    final seenIds = <String>{};

    await Future.wait(queries.map((q) async {
      try {
        final uri = Uri.https('photon.komoot.io', '/api/', {
          'q': q,
          'lat': lat.toString(),
          'lon': lng.toString(),
          'limit': '30',
        });
        final response = await http.get(
          uri,
          headers: const {
            'User-Agent': 'MosqueFinderApp/1.3.0',
            'Accept': 'application/json',
          },
        ).timeout(const Duration(seconds: 6));

        if (response.statusCode != 200) return;

        final decoded = jsonDecode(utf8.decode(response.bodyBytes))
            as Map<String, dynamic>;
        final features = decoded['features'] as List<dynamic>? ?? const [];

        for (final raw in features) {
          final f = raw as Map<String, dynamic>;
          final geom = f['geometry'] as Map<String, dynamic>?;
          final coords = geom?['coordinates'] as List<dynamic>?;
          if (coords == null || coords.length < 2) continue;

          final mLng = (coords[0] as num).toDouble();
          final mLat = (coords[1] as num).toDouble();
          final dist = MosqueModel.calculateDistanceMeters(lat, lng, mLat, mLng);
          if (dist > maxRadiusMeters) continue;

          final props = f['properties'] as Map<String, dynamic>? ?? const {};
          final osmId = props['osm_id']?.toString() ?? '${mLat}_$mLng';
          final id = 'osm_$osmId';
          if (!seenIds.add(id)) continue;

          final osmValue = (props['osm_value'] as String?) ?? '';
          final osmKey = (props['osm_key'] as String?) ?? '';
          final rawName = (props['name'] as String?)?.trim() ?? '';
          final isMosqueLike = osmValue == 'place_of_worship' ||
              osmValue == 'mosque' ||
              osmKey == 'amenity' ||
              rawName.contains('مسجد') ||
              rawName.contains('جامع') ||
              rawName.contains('زاوية') ||
              rawName.toLowerCase().contains('mosque') ||
              rawName.toLowerCase().contains('masjid');
          if (!isMosqueLike) continue;

          final street = props['street'] as String?;
          final district = _firstNonEmpty([
            props['district'] as String?,
            props['locality'] as String?,
            props['city'] as String?,
          ]);
          final addressParts = [
            if (street != null && street.trim().isNotEmpty) street.trim(),
            if (district != null && district.trim().isNotEmpty) district.trim(),
          ];

          collected.add(
            MosqueModel(
              id: id,
              nameAr: rawName.isNotEmpty ? rawName : 'مسجد',
              nameEn: rawName.isNotEmpty ? rawName : 'Mosque',
              neighborhood: district ?? 'قريب منك',
              address: addressParts.isNotEmpty
                  ? addressParts.join('، ')
                  : 'مسجد مسجل على الخريطة',
              distance: dist,
              latitude: mLat,
              longitude: mLng,
              status: MosqueStatus.verified,
              source: MosqueSource.mapPlace,
              facilities: const MosqueFacilities(wuduFacilities: true),
              prayerTimes: PrayerTimesCalculator.calculate(lat: mLat, lng: mLng),
              iqamaTimes: PrayerTimesCalculator.calculateIqama(lat: mLat, lng: mLng),
              description:
                  'مسجد حقيقي مسجل في بيانات الخرائط العالمية.',
            ),
          );
        }
      } catch (e) {
        debugPrint('Photon ($q) error: $e');
      }
    }));

    return collected;
  }

  static Future<List<MosqueModel>> _queryOverpassWithMirrors({
    required double lat,
    required double lng,
    required int radiusMeters,
  }) async {
    // Fast nwr query without slow regex so Overpass responds reliably
    final query = '''
[out:json][timeout:10];
(
  nwr["amenity"="place_of_worship"]["religion"="muslim"](around:$radiusMeters,$lat,$lng);
  nwr["building"="mosque"](around:$radiusMeters,$lat,$lng);
  nwr["amenity"="place_of_worship"]["religion"="islam"](around:$radiusMeters,$lat,$lng);
);
out center 100;
''';

    for (final endpoint in _overpassMirrors) {
      try {
        final response = await http
            .post(
              Uri.parse(endpoint),
              headers: const {
                'Content-Type': 'application/x-www-form-urlencoded',
                'User-Agent': 'MosqueFinderApp/1.3.0',
                'Accept': 'application/json',
              },
              body: {'data': query},
            )
            .timeout(const Duration(seconds: 10));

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
        mosques.take(120).map((m) => m.toCacheJson()).toList(),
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

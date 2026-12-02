// lib/data/datasources/remote/osm_mosque_datasource.dart
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../models/mosque_model.dart';

class OsmMosqueDataSource {
  static const _overpassUrl = 'https://overpass-api.de/api/interpreter';

  /// Fetches real existing mosques around [lat], [lng] from OpenStreetMap.
  static Future<List<MosqueModel>> fetchNearbyMosques({
    required double lat,
    required double lng,
    int radiusMeters = 2500,
  }) async {
    try {
      final query = '''
[out:json][timeout:12];
(
  node["amenity"="place_of_worship"]["religion"="muslim"](around:$radiusMeters,$lat,$lng);
  way["amenity"="place_of_worship"]["religion"="muslim"](around:$radiusMeters,$lat,$lng);
);
out center 40;
''';
      final response = await http
          .post(
            Uri.parse(_overpassUrl),
            headers: {
              'Content-Type': 'application/x-www-form-urlencoded',
              'User-Agent': 'MosqueFinderApp/1.2.0',
            },
            body: {'data': query},
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode != 200) return const [];

      final decoded = jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
      final elements = decoded['elements'] as List<dynamic>? ?? const [];

      final results = <MosqueModel>[];
      for (final raw in elements) {
        final el = raw as Map<String, dynamic>;
        final tags = el['tags'] as Map<String, dynamic>? ?? const {};

        final double? mLat = (el['lat'] as num?)?.toDouble() ??
            (el['center']?['lat'] as num?)?.toDouble();
        final double? mLng = (el['lon'] as num?)?.toDouble() ??
            (el['center']?['lon'] as num?)?.toDouble();
        if (mLat == null || mLng == null) continue;

        final nameAr = (tags['name:ar'] as String?)?.trim().isNotEmpty == true
            ? tags['name:ar'] as String
            : ((tags['name'] as String?)?.trim().isNotEmpty == true
                ? tags['name'] as String
                : 'مسجد');
        final nameEn = (tags['name:en'] as String?)?.trim().isNotEmpty == true
            ? tags['name:en'] as String
            : ((tags['name'] as String?)?.trim().isNotEmpty == true
                ? tags['name'] as String
                : 'Mosque');

        final street = tags['addr:street'] as String?;
        final suburb = tags['addr:suburb'] as String? ??
            tags['addr:neighbourhood'] as String? ??
            tags['addr:city'] as String?;
        final addressParts = [
          if (street != null && street.isNotEmpty) street,
          if (suburb != null && suburb.isNotEmpty) suburb,
        ];
        final address = addressParts.isNotEmpty
            ? addressParts.join('، ')
            : 'مسجد مسجل على الخريطة';

        final distance = MosqueModel.calculateDistanceMeters(
          lat,
          lng,
          mLat,
          mLng,
        );

        results.add(
          MosqueModel(
            id: 'osm_${el['id']}',
            nameAr: nameAr,
            nameEn: nameEn,
            neighborhood: suburb ?? 'قريب منك',
            address: address,
            distance: distance,
            latitude: mLat,
            longitude: mLng,
            status: MosqueStatus.verified,
            source: MosqueSource.mapPlace,
            facilities: MosqueFacilities(
              womenPrayerArea: tags['female'] == 'yes',
              wuduFacilities: true,
              wheelchairAccess: tags['wheelchair'] == 'yes',
              airConditioning: tags['air_conditioning'] == 'yes',
            ),
            prayerTimes: const PrayerTimes(
              fajr: '٤:٥٢ ص',
              sunrise: '٦:١٠ ص',
              dhuhr: '١٢:٠٤ م',
              asr: '٣:٢٨ م',
              maghrib: '٦:٠١ م',
              isha: '٧:١٩ م',
            ),
            iqamaTimes: const IqamaTimes(
              fajr: '٥:٠٥ ص',
              dhuhr: '١٢:٤٥ م',
              asr: '٣:٤٥ م',
              maghrib: '٦:٠٥ م',
              isha: '٧:٣٠ م',
            ),
            description:
                'مسجد مسجل في بيانات الخرائط العالمية (Google / OpenStreetMap).',
          ),
        );
      }

      results.sort((a, b) => a.distance.compareTo(b.distance));
      return results;
    } catch (e) {
      debugPrint('OSM Overpass fetch error: $e');
      return const [];
    }
  }
}

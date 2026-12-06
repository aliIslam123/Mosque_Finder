// lib/features/mosques/providers/mosques_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/services/firebase_service.dart';
import '../../../core/services/location_service.dart';
import '../../../data/datasources/local/mock_mosque_datasource.dart';
import '../../../data/datasources/remote/firestore_mosque_datasource.dart';
import '../../../data/datasources/remote/osm_mosque_datasource.dart';
import '../../../data/models/mosque_model.dart';
import '../../../data/models/mosque_review_model.dart';

/// Requests GPS permission and returns full [LocationResult] with status.
final locationResultProvider = FutureProvider<LocationResult>((ref) async {
  return LocationService.getCurrentLocation(requestPermissionIfNeeded: true);
});

/// Continuous live GPS stream when permission is ready (updates every 30m).
final livePositionStreamProvider = StreamProvider<Position>((ref) {
  final result = ref.watch(locationResultProvider).valueOrNull;
  if (result == null || result.status != LocationStatus.ready) {
    return const Stream.empty();
  }
  return LocationService.watchPosition(distanceFilterMeters: 30);
});

/// Convenience provider returning the latest live [Position?].
final userLocationProvider = FutureProvider<Position?>((ref) async {
  final live = ref.watch(livePositionStreamProvider).valueOrNull;
  if (live != null) return live;
  final result = await ref.watch(locationResultProvider.future);
  return result.position;
});

/// Real-time stream of app-added mosques from Firebase Firestore.
final mosquesStreamProvider = StreamProvider<List<MosqueModel>>((ref) {
  final pos = ref.watch(userLocationProvider).valueOrNull;
  if (!FirebaseService.isAvailable) {
    return Stream.value(
      MockMosqueDataSource.getAll(
        userLat: pos?.latitude,
        userLng: pos?.longitude,
      ),
    );
  }
  return FirestoreMosqueDataSource.watchMosques(
    userLat: pos?.latitude,
    userLng: pos?.longitude,
  );
});

/// Real existing mosques fetched from OpenStreetMap around the user's GPS.
/// Quantizes coordinates to ~250m grid cells so small GPS jitter doesn't
/// re-trigger Overpass HTTP calls, while moving >250m fetches fresh mosques.
final _osmGridProvider = Provider<(double, double)?>((ref) {
  final pos = ref.watch(userLocationProvider).valueOrNull;
  if (pos == null) return null;
  // ~0.0025 deg ≈ 275 meters
  final qLat = (pos.latitude * 400).round() / 400.0;
  final qLng = (pos.longitude * 400).round() / 400.0;
  return (qLat, qLng);
});

final osmMosquesProvider = FutureProvider<List<MosqueModel>>((ref) async {
  final grid = ref.watch(_osmGridProvider);
  if (grid == null) {
    // Wait briefly for initial location resolution
    final pos = await ref.watch(userLocationProvider.future);
    if (pos == null) {
      return OsmMosqueDataSource.loadCachedMosques(
        userLat: 30.0444,
        userLng: 31.2357,
      );
    }
    return OsmMosqueDataSource.fetchNearbyMosques(
      lat: pos.latitude,
      lng: pos.longitude,
      radiusMeters: 3000,
    );
  }
  return OsmMosqueDataSource.fetchNearbyMosques(
    lat: grid.$1,
    lng: grid.$2,
    radiusMeters: 3000,
  );
});

/// Combined list: App-added mosques (Firebase) + Real Map mosques (OSM).
/// Recalculates exact distance from live user GPS and sorts nearest-first.
final combinedMosquesProvider = Provider<List<MosqueModel>>((ref) {
  final pos = ref.watch(userLocationProvider).valueOrNull;
  final appMosques = ref.watch(mosquesStreamProvider).valueOrNull ??
      MockMosqueDataSource.getAll(
        userLat: pos?.latitude,
        userLng: pos?.longitude,
      );
  final mapMosques = ref.watch(osmMosquesProvider).valueOrNull ?? const [];

  final combined = <MosqueModel>[];

  MosqueModel withLiveDistance(MosqueModel m) {
    if (pos == null) return m;
    final d = MosqueModel.calculateDistanceMeters(
      pos.latitude,
      pos.longitude,
      m.latitude,
      m.longitude,
    );
    return m.copyWith(distance: d);
  }

  for (final appM in appMosques) {
    combined.add(withLiveDistance(appM));
  }

  for (final mapM in mapMosques) {
    // Avoid duplicating a mosque already added in the app within 40 meters
    final isDuplicate = appMosques.any((appM) =>
        MosqueModel.calculateDistanceMeters(
          appM.latitude,
          appM.longitude,
          mapM.latitude,
          mapM.longitude,
        ) <
        40);
    if (!isDuplicate) {
      combined.add(withLiveDistance(mapM));
    }
  }

  combined.sort((a, b) => a.distance.compareTo(b.distance));
  return combined;
});

/// Real-time reviews stream for a specific mosque ID.
final mosqueReviewsProvider =
    StreamProvider.family<List<MosqueReviewModel>, String>((ref, mosqueId) {
  return FirestoreMosqueDataSource.watchReviews(mosqueId);
});

// lib/features/mosques/providers/mosques_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/services/firebase_service.dart';
import '../../../data/datasources/local/mock_mosque_datasource.dart';
import '../../../data/datasources/remote/firestore_mosque_datasource.dart';
import '../../../data/datasources/remote/osm_mosque_datasource.dart';
import '../../../data/models/mosque_model.dart';
import '../../../data/models/mosque_review_model.dart';

/// Requests GPS permission and returns the user's live GPS position.
final userLocationProvider = FutureProvider<Position?>((ref) async {
  try {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return null;

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
    } catch (_) {
      return await Geolocator.getLastKnownPosition();
    }
  } catch (_) {}
  return null;
});

/// Real-time stream of app-added mosques from Firebase Firestore.
final mosquesStreamProvider = StreamProvider<List<MosqueModel>>((ref) {
  final pos = ref.watch(userLocationProvider).valueOrNull;
  if (!FirebaseService.isAvailable) {
    return Stream.value(MockMosqueDataSource.getAll());
  }
  return FirestoreMosqueDataSource.watchMosques(
    userLat: pos?.latitude,
    userLng: pos?.longitude,
  );
});

/// Real existing mosques fetched from OpenStreetMap around the user's GPS.
final osmMosquesProvider = FutureProvider<List<MosqueModel>>((ref) async {
  final pos = await ref.watch(userLocationProvider.future);
  final lat = pos?.latitude ?? 29.9600;
  final lng = pos?.longitude ?? 31.2500;
  return OsmMosqueDataSource.fetchNearbyMosques(
    lat: lat,
    lng: lng,
    radiusMeters: 2500,
  );
});

/// Combined list: App-added mosques (Firebase) + Real Map mosques (OSM/Google).
final combinedMosquesProvider = Provider<List<MosqueModel>>((ref) {
  final appMosques = ref.watch(mosquesStreamProvider).valueOrNull ??
      MockMosqueDataSource.getAll();
  final mapMosques = ref.watch(osmMosquesProvider).valueOrNull ?? const [];

  final combined = List<MosqueModel>.from(appMosques);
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
      combined.add(mapM);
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

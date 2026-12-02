// lib/features/mosques/providers/mosques_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/services/firebase_service.dart';
import '../../../data/datasources/local/mock_mosque_datasource.dart';
import '../../../data/datasources/remote/firestore_mosque_datasource.dart';
import '../../../data/models/mosque_model.dart';
import '../../../data/models/mosque_review_model.dart';

/// Optional live GPS coordinates for accurate distance calculation
final userLocationProvider = FutureProvider<Position?>((ref) async {
  try {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      return null;
    }
    if (permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always) {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 4),
        ),
      );
    }
  } catch (_) {}
  return null;
});

/// Single source of truth for all mosques (live from Firestore with local fallback).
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

/// Real-time reviews stream for a specific mosque ID.
final mosqueReviewsProvider =
    StreamProvider.family<List<MosqueReviewModel>, String>((ref, mosqueId) {
  return FirestoreMosqueDataSource.watchReviews(mosqueId);
});

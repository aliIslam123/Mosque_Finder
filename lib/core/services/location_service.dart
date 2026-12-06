// lib/core/services/location_service.dart
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

enum LocationStatus {
  loading,
  ready,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  error,
}

class LocationResult {
  final Position? position;
  final LocationStatus status;
  final String? errorMessage;

  const LocationResult({
    this.position,
    required this.status,
    this.errorMessage,
  });

  bool get hasPosition => position != null;
  bool get needsPermission =>
      status == LocationStatus.permissionDenied ||
      status == LocationStatus.permissionDeniedForever;
  bool get needsGpsEnabled => status == LocationStatus.serviceDisabled;
}

class LocationService {
  /// Ensures location service & permissions are granted and fetches current GPS.
  /// Falls back to medium accuracy and last known position for indoor reliability.
  static Future<LocationResult> getCurrentLocation({
    bool requestPermissionIfNeeded = true,
  }) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        final lastKnown = await _safeLastKnown();
        return LocationResult(
          position: lastKnown,
          status: LocationStatus.serviceDisabled,
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied &&
          requestPermissionIfNeeded) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        return const LocationResult(status: LocationStatus.permissionDenied);
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationResult(
          status: LocationStatus.permissionDeniedForever,
        );
      }

      // 1. Try high accuracy GPS fix
      try {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 10),
          ),
        );
        return LocationResult(position: pos, status: LocationStatus.ready);
      } catch (e) {
        debugPrint('High accuracy GPS timeout/error: $e');
      }

      // 2. Fallback to medium/balanced accuracy (network/cell/wifi fix indoors)
      try {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 6),
          ),
        );
        return LocationResult(position: pos, status: LocationStatus.ready);
      } catch (e) {
        debugPrint('Medium accuracy GPS timeout/error: $e');
      }

      // 3. Fallback to last known cached GPS
      final lastKnown = await _safeLastKnown();
      if (lastKnown != null) {
        return LocationResult(
          position: lastKnown,
          status: LocationStatus.ready,
        );
      }

      return const LocationResult(
        status: LocationStatus.error,
        errorMessage: 'Unable to determine GPS position',
      );
    } catch (e) {
      debugPrint('LocationService error: $e');
      return LocationResult(
        status: LocationStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  /// Continuous position stream for live tracking as the user moves.
  static Stream<Position> watchPosition({int distanceFilterMeters = 25}) {
    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilterMeters,
      ),
    );
  }

  static Future<Position?> _safeLastKnown() async {
    try {
      return await Geolocator.getLastKnownPosition();
    } catch (_) {
      return null;
    }
  }

  static Future<bool> openLocationSettings() =>
      Geolocator.openLocationSettings();

  static Future<bool> openAppSettings() => Geolocator.openAppSettings();
}

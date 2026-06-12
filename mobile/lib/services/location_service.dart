import 'dart:math';
import 'package:geolocator/geolocator.dart';
import '../config/app_config.dart';

/// Location service — handles GPS retrieval and client-side radius validation.
class LocationService {
  /// Get current device position with high accuracy.
  /// Handles permission requests.
  Future<Position> getCurrentPosition() async {
    // Check if location services are enabled
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw LocationException('Location services are disabled. Please enable GPS.');
    }

    // Check permissions
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw LocationException('Location permission denied.');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw LocationException(
        'Location permission permanently denied. '
        'Please enable it in app settings.',
      );
    }

    // Get position with high accuracy
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
        timeLimit: Duration(seconds: 15),
      ),
    );

    return position;
  }

  /// Calculate distance between user position and office.
  /// Returns distance in meters.
  double calculateDistanceToOffice(double lat, double lng) {
    return _haversineDistance(
      lat,
      lng,
      AppConfig.officeLatitude,
      AppConfig.officeLongitude,
    );
  }

  /// Client-side GPS validation (pre-check before sending to server).
  /// Returns { valid, distance, maxRadius }.
  Map<String, dynamic> validateLocation(double lat, double lng) {
    final distance = calculateDistanceToOffice(lat, lng);
    final valid = distance <= AppConfig.maxRadiusMeters;

    return {
      'valid': valid,
      'distance': distance,
      'maxRadius': AppConfig.maxRadiusMeters,
    };
  }

  /// Haversine distance calculation in meters.
  double _haversineDistance(
    double lat1, double lon1,
    double lat2, double lon2,
  ) {
    const earthRadius = 6371000.0; // meters
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);

    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) *
            cos(_toRadians(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);

    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c;
  }

  double _toRadians(double degrees) => degrees * pi / 180;
}

/// Custom exception for location errors.
class LocationException implements Exception {
  final String message;
  LocationException(this.message);

  @override
  String toString() => message;
}

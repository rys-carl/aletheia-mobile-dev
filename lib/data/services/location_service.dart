import 'package:geolocator/geolocator.dart';

/// Result of an optional on-device GPS coordinate lookup.
class LocationLookupResult {
  const LocationLookupResult._({
    this.latitude,
    this.longitude,
    this.message,
  });

  const LocationLookupResult.success(double lat, double lng)
      : this._(latitude: lat, longitude: lng);

  const LocationLookupResult.unavailable(String message)
      : this._(message: message);

  final double? latitude;
  final double? longitude;
  final String? message;

  bool get hasCoordinates => latitude != null && longitude != null;
}

/// Stateless wrapper around `geolocator` for optional offline GPS coordinate
/// capture. Location permission is never mandatory.
class LocationService {
  Future<LocationLookupResult> getCurrentCoordinates() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return const LocationLookupResult.unavailable(
        'Location services are turned off.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return const LocationLookupResult.unavailable(
        'Location permission was not granted.',
      );
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );
      return LocationLookupResult.success(
        position.latitude,
        position.longitude,
      );
    } catch (_) {
      return const LocationLookupResult.unavailable(
        'Could not determine current coordinates.',
      );
    }
  }
}

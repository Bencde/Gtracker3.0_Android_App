import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// Represents a location lookup failure with a user-displayable message.
class LocationRequestException implements Exception {
  /// Creates a location error with the supplied [message].
  const LocationRequestException(this.message);

  /// Message explaining why the location could not be retrieved.
  final String message;

  /// Returns the message used by the UI to report the lookup failure.
  @override
  String toString() => message;
}

/// Retrieves the phone's current location through the platform location APIs.
class AppLocationService {
  /// Creates a stateless location service.
  const AppLocationService();

  /// Checks service permissions and returns the current position if available.
  Future<LatLng?> getCurrentLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationRequestException(
        'Turn on location services on your phone.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationRequestException(
        'Location access is disabled. Enable it in the app settings.',
      );
    }
    if (permission == LocationPermission.denied) {
      throw const LocationRequestException('Location permission denied.');
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
    return LatLng(position.latitude, position.longitude);
  }
}

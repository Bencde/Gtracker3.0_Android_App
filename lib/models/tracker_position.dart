/// A geographic position in decimal degrees.
class TrackerPosition {
  /// Creates a position from decimal latitude and longitude values.
  const TrackerPosition({required this.latitude, required this.longitude});

  /// Latitude in decimal degrees, within -90 and 90.
  final double latitude;

  /// Longitude in decimal degrees, within -180 and 180.
  final double longitude;

  /// Parses and validates a position from the tracker's JSON response.
  factory TrackerPosition.fromJson(Map<String, dynamic> data) {
    final lat = data['lat'];
    final lon = data['lon'];
    if (lat is! num ||
        lon is! num ||
        !lat.isFinite ||
        !lon.isFinite ||
        lat < -90 ||
        lat > 90 ||
        lon < -180 ||
        lon > 180) {
      throw const FormatException('Érvénytelen GPS-koordináta.');
    }
    return TrackerPosition(latitude: lat.toDouble(), longitude: lon.toDouble());
  }
}

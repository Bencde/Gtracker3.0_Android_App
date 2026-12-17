import 'package:flutter_test/flutter_test.dart';
import 'package:gtracker3/models/saved_route.dart';
import 'package:gtracker3/models/tracker_position.dart';

void main() {
  test('saved route JSON round trip preserves route metadata and points', () {
    final route = SavedRoute(
      id: 'gtracker/01:3',
      recordingNumber: 3,
      name: 'Recording 3',
      trackerPrefix: 'gtracker/01',
      points: const [
        TrackerPosition(latitude: 47.4979, longitude: 19.0404),
        TrackerPosition(latitude: 47.5, longitude: 19.05),
      ],
      createdAt: DateTime.utc(2026, 12, 17, 16),
      updatedAt: DateTime.utc(2026, 12, 17, 16, 5),
      colorValue: 0xFF336699,
      isVisible: true,
      status: SavedRouteStatus.recording,
    );

    final restored = SavedRoute.fromJson(
      Map<String, dynamic>.from(route.toJson()),
    );

    expect(restored.id, route.id);
    expect(restored.recordingNumber, route.recordingNumber);
    expect(restored.name, route.name);
    expect(restored.trackerPrefix, route.trackerPrefix);
    expect(restored.points, hasLength(2));
    expect(restored.points.first.latitude, 47.4979);
    expect(restored.points.first.longitude, 19.0404);
    expect(restored.createdAt, route.createdAt);
    expect(restored.updatedAt, route.updatedAt);
    expect(restored.colorValue, route.colorValue);
    expect(restored.isVisible, route.isVisible);
    expect(restored.status, route.status);
  });

  test('saved route rejects invalid point data when loading JSON', () {
    final route = SavedRoute(
      id: 'gtracker/01:1',
      recordingNumber: 1,
      name: 'Recording 1',
      trackerPrefix: 'gtracker/01',
      points: const [],
      createdAt: DateTime.utc(2026, 12, 17),
      updatedAt: DateTime.utc(2026, 12, 17),
      colorValue: 0xFF336699,
      isVisible: false,
      status: SavedRouteStatus.completed,
    ).toJson();

    route['points'] = [
      {'lat': 91, 'lon': 19},
    ];

    expect(
      () => SavedRoute.fromJson(Map<String, dynamic>.from(route)),
      throwsFormatException,
    );
  });
}

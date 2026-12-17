import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gtracker3/features/tracker/widgets/tracker_map_view.dart';
import 'package:gtracker3/models/saved_route.dart';
import 'package:gtracker3/models/tracker_position.dart';

void main() {
  testWidgets('draws every visible route using its saved color', (
    tester,
  ) async {
    final routes = [
      _route(id: 'gtracker/01:1', colorValue: 0xFF336699),
      _route(id: 'gtracker/01:2', colorValue: 0xFF993366),
      _route(id: 'gtracker/01:3', colorValue: 0xFF669933, isVisible: false),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: TrackerMapView(savedRoutes: routes)),
      ),
    );

    final layer = tester.widget<PolylineLayer>(find.byType(PolylineLayer));
    expect(layer.polylines, hasLength(2));
    expect(layer.polylines.map((polyline) => polyline.color).toSet(), {
      const Color(0xFF336699),
      const Color(0xFF993366),
    });
  });
}

SavedRoute _route({
  required String id,
  required int colorValue,
  bool isVisible = true,
}) {
  return SavedRoute(
    id: id,
    recordingNumber: int.parse(id.split(':').last),
    name: 'Route ${id.split(':').last}',
    trackerPrefix: 'gtracker/01',
    points: const [
      TrackerPosition(latitude: 47.4979, longitude: 19.0404),
      TrackerPosition(latitude: 47.5, longitude: 19.05),
    ],
    createdAt: DateTime.utc(2026, 12, 17),
    updatedAt: DateTime.utc(2026, 12, 17),
    colorValue: colorValue,
    isVisible: isVisible,
    status: SavedRouteStatus.completed,
  );
}

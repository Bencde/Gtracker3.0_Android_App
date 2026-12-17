import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gtracker3/features/tracker/widgets/saved_routes_sheet.dart';
import 'package:gtracker3/models/saved_route.dart';
import 'package:gtracker3/models/tracker_position.dart';

void main() {
  final route = SavedRoute(
    id: 'gtracker/01:1',
    recordingNumber: 1,
    name: 'Rögzítés 1',
    trackerPrefix: 'gtracker/01',
    points: const [
      TrackerPosition(latitude: 47.4979, longitude: 19.0404),
      TrackerPosition(latitude: 47.5, longitude: 19.05),
    ],
    createdAt: DateTime.utc(2026, 12, 17, 16),
    updatedAt: DateTime.utc(2026, 12, 17, 16, 5),
    colorValue: 0xFF336699,
    isVisible: false,
    status: SavedRouteStatus.completed,
  );

  Widget buildSheet({
    List<SavedRoute>? routes,
    required Future<void> Function(SavedRoute, bool) onVisibilityChanged,
    required Future<void> Function(SavedRoute) onDelete,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: SavedRoutesSheet(
          routes: routes ?? [route],
          isLoading: false,
          errorMessage: null,
          onRetry: () {},
          onVisibilityChanged: onVisibilityChanged,
          onDelete: onDelete,
          onClose: () {},
        ),
      ),
    );
  }

  testWidgets('route checkbox toggles visibility independently', (
    tester,
  ) async {
    bool? requestedVisibility;
    await tester.pumpWidget(
      buildSheet(
        onVisibilityChanged: (route, visible) async {
          requestedVisibility = visible;
        },
        onDelete: (route) async {},
      ),
    );

    final checkbox = tester.widget<Checkbox>(find.byType(Checkbox));
    expect(checkbox.shape, isA<CircleBorder>());
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();

    expect(requestedVisibility, isTrue);
  });

  testWidgets('empty route list explains that no routes are saved', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildSheet(
        routes: const [],
        onVisibilityChanged: (route, visible) async {},
        onDelete: (route) async {},
      ),
    );

    expect(find.text('No downloaded routes yet.'), findsOneWidget);
  });

  testWidgets('route deletion can be cancelled before confirmation', (
    tester,
  ) async {
    String? deletedRouteId;
    await tester.pumpWidget(
      buildSheet(
        onVisibilityChanged: (route, visible) async {},
        onDelete: (route) async {
          deletedRouteId = route.id;
        },
      ),
    );

    await tester.tap(find.byTooltip('Delete Rögzítés 1'));
    await tester.pumpAndSettle();
    expect(deletedRouteId, isNull);

    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(deletedRouteId, isNull);

    await tester.tap(find.byTooltip('Delete Rögzítés 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(deletedRouteId, route.id);
  });
}

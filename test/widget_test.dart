import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gtracker3/main.dart';

/// Covers the tracker screen's key disconnected and map interactions.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    sqflite.databaseFactory = databaseFactoryFfi;
  });

  // Tracker-only actions remain disabled until a tracker is paired.
  testWidgets('tracker controls are disabled until connected', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp(installationId: 'test-install-id'));

    final positionButton = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Single position'),
        matching: find.byType(FilledButton),
      ),
    );
    expect(positionButton.onPressed, isNull);

    final recordingButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Continuous recording'),
    );
    expect(recordingButton.onPressed, isNull);

    for (final tooltip in [
      'Request status',
      'Sensor test',
      'Flash test',
      'ADC test',
      'Connect tracker to use GPS',
      'Turn off tracker',
    ]) {
      final buttonFinder = find.ancestor(
        of: find.byTooltip(tooltip),
        matching: find.byType(IconButton),
      );
      expect(tester.widget<IconButton>(buttonFinder).onPressed, isNull);
    }

    final phoneLocationButtonFinder = find.ancestor(
      of: find.byTooltip('Show my location'),
      matching: find.byType(FloatingActionButton),
    );
    expect(
      tester.widget<FloatingActionButton>(phoneLocationButtonFinder).onPressed,
      isNotNull,
    );

    final connectionButtonFinder = find.ancestor(
      of: find.byTooltip('Manage connection'),
      matching: find.byType(FloatingActionButton),
    );
    final connectionButton = tester.widget<FloatingActionButton>(
      connectionButtonFinder,
    );
    expect(connectionButton.onPressed, isNotNull);

    await tester.tap(connectionButtonFinder);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Connect'))
          .onPressed,
      isNotNull,
    );

    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Disconnect'),
          )
          .onPressed,
      isNull,
    );
  });

  // Drag gestures should update the camera position without a tracker fix.
  testWidgets('map can be panned', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp(installationId: 'test-install-id'));

    final mapFinder = find.byType(FlutterMap);
    expect(mapFinder, findsOneWidget);

    final tileLayerFinder = find.byType(TileLayer);
    final initialCenter = MapCamera.of(tester.element(tileLayerFinder)).center;

    await tester.drag(mapFinder, const Offset(80, 60));
    await tester.pump(const Duration(milliseconds: 300));

    final movedCenter = MapCamera.of(tester.element(tileLayerFinder)).center;
    expect(movedCenter, isNot(initialCenter));
  });

  // Invalid prefixes are rejected before any broker connection is attempted.
  testWidgets('invalid tracker prefix shows an error without connecting', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp(installationId: 'test-install-id'));
    await tester.tap(find.byTooltip('Manage connection'));
    await tester.pumpAndSettle();

    expect(find.text('Tracker prefix'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'tracker/01');
    await tester.tap(find.widgetWithText(FilledButton, 'Connect'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Invalid tracker prefix.'), findsOneWidget);
    expect(find.text('Not connected'), findsNWidgets(2));
  });

  testWidgets('missing tracker configuration shows setup guidance', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp(installationId: 'test-install-id'));
    await tester.tap(find.byTooltip('Manage connection'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Connect'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Missing tracker configuration:'),
      findsOneWidget,
    );
    expect(find.textContaining('MQTT_BROKER_HOST'), findsOneWidget);
    expect(find.text('Not connected'), findsNWidgets(2));
  });
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gtracker3/models/saved_route.dart';
import 'package:gtracker3/models/tracker_position.dart';
import 'package:gtracker3/services/saved_route_repository.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late SavedRouteRepository repository;
  late Directory databaseDirectory;
  late String databasePath;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    databaseDirectory = await Directory.systemTemp.createTemp(
      'gtracker3_routes_test_',
    );
    databasePath = p.join(databaseDirectory.path, 'routes.db');
    repository = SavedRouteRepository(
      databaseFactory: databaseFactoryFfi,
      databasePath: databasePath,
    );
  });

  tearDown(() async {
    await repository.close();
    await databaseDirectory.delete(recursive: true);
  });

  test(
    'creates numbered recordings and persists the current recording ID',
    () async {
      final first = await repository.createRecording(
        trackerPrefix: 'gtracker/01',
      );

      expect(first.recordingNumber, 1);
      expect(first.id, 'gtracker/01:1');
      expect(await repository.getCurrentRecordingId('gtracker/01'), first.id);
      await expectLater(
        repository.createRecording(trackerPrefix: 'gtracker/01'),
        throwsStateError,
      );

      await repository.completeRecording(first.id);
      final second = await repository.createRecording(
        trackerPrefix: 'gtracker/01',
      );

      expect(second.recordingNumber, 2);
      expect(second.colorValue, isNot(first.colorValue));
      expect(await repository.getCurrentRecordingId('gtracker/01'), second.id);
    },
  );

  test(
    'updates a route, lists it, and retains its ID after completion',
    () async {
      final route = await repository.createRecording(
        trackerPrefix: 'gtracker/01',
      );
      final updatedAt = route.updatedAt.add(const Duration(minutes: 1));
      final updatedRoute = route.copyWith(
        points: const [
          TrackerPosition(latitude: 47.4979, longitude: 19.0404),
          TrackerPosition(latitude: 47.5, longitude: 19.05),
        ],
        updatedAt: updatedAt,
        isVisible: true,
      );

      await repository.saveRoute(updatedRoute);

      final restored = await repository.getRoute(route.id);
      expect(restored?.points, hasLength(2));
      expect(restored?.isVisible, isTrue);
      expect(restored?.updatedAt, updatedAt);
      final routes = await repository.getRoutes();
      expect(routes, hasLength(1));
      expect(routes.single.id, updatedRoute.id);

      final completed = await repository.completeRecording(route.id);
      expect(completed.status, SavedRouteStatus.completed);
      expect(completed.points, hasLength(2));
      expect(await repository.getCurrentRecordingId('gtracker/01'), route.id);
    },
  );

  test('download refreshes one route and ignores empty results', () async {
    final route = await repository.createRecording(
      trackerPrefix: 'gtracker/01',
    );
    final points = const [
      TrackerPosition(latitude: 47.4979, longitude: 19.0404),
      TrackerPosition(latitude: 47.5, longitude: 19.05),
    ];
    final refreshedPoints = const [
      TrackerPosition(latitude: 47.51, longitude: 19.06),
      TrackerPosition(latitude: 47.52, longitude: 19.07),
    ];
    final expectedPoints = [
      for (final point in refreshedPoints)
        {'lat': point.latitude, 'lon': point.longitude},
    ];

    final downloaded = await repository.updateDownloadedRoute(
      id: route.id,
      points: points,
    );
    final refreshedDownload = await repository.updateDownloadedRoute(
      id: route.id,
      points: refreshedPoints,
    );
    final emptyResult = await repository.updateDownloadedRoute(
      id: route.id,
      points: const [],
    );
    final refreshed = await repository.getRoute(route.id);

    expect(downloaded?.points, hasLength(2));
    expect(downloaded?.isVisible, isTrue);
    expect(downloaded?.colorValue, route.colorValue);
    expect(downloaded?.createdAt, route.createdAt);
    expect(refreshedDownload?.id, route.id);
    expect(
      refreshedDownload?.points
          .map((point) => {'lat': point.latitude, 'lon': point.longitude})
          .toList(),
      expectedPoints,
    );
    expect(emptyResult, isNull);
    expect(
      refreshed?.points
          .map((point) => {'lat': point.latitude, 'lon': point.longitude})
          .toList(),
      expectedPoints,
    );
    expect(await repository.getRoutes(), hasLength(1));
  });

  test('deleting a route removes it and does not reuse its number', () async {
    final route = await repository.createRecording(
      trackerPrefix: 'gtracker/01',
    );

    await repository.deleteRoute(route.id);

    expect(await repository.getRoute(route.id), isNull);
    expect(await repository.getCurrentRecordingId('gtracker/01'), isNull);

    final nextRoute = await repository.createRecording(
      trackerPrefix: 'gtracker/01',
    );
    expect(nextRoute.recordingNumber, 2);
  });

  test('saved routes and current ID survive reopening the database', () async {
    final route = await repository.createRecording(
      trackerPrefix: 'gtracker/01',
    );
    final visibleRoute = route.copyWith(
      points: const [
        TrackerPosition(latitude: 47.4979, longitude: 19.0404),
        TrackerPosition(latitude: 47.5, longitude: 19.05),
      ],
      isVisible: true,
      updatedAt: route.updatedAt.add(const Duration(minutes: 1)),
    );
    await repository.saveRoute(visibleRoute);
    await repository.close();
    repository = SavedRouteRepository(
      databaseFactory: databaseFactoryFfi,
      databasePath: databasePath,
    );

    final restored = await repository.getRoute(route.id);
    expect(restored?.id, route.id);
    expect(restored?.points, hasLength(2));
    expect(restored?.isVisible, isTrue);
    expect(await repository.getCurrentRecordingId('gtracker/01'), route.id);
  });
}

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:gtracker3/models/saved_route.dart';
import 'package:gtracker3/models/tracker_position.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _databaseName = 'gtracker3_routes.db';
const _databaseVersion = 1;
const _routesTable = 'saved_routes';
const _sequencesTable = 'route_sequences';
const _currentRecordingsTable = 'current_recordings';

/// Stores saved routes and recording state in a local SQLite database.
class SavedRouteRepository {
  /// Creates a repository, optionally injecting a database for tests.
  SavedRouteRepository({DatabaseFactory? databaseFactory, this.databasePath})
    : _databaseFactoryOverride = databaseFactory;

  final DatabaseFactory? _databaseFactoryOverride;
  final String? databasePath;
  Future<Database>? _databaseFuture;

  /// Creates and persists the next numbered recording for [trackerPrefix].
  ///
  /// The sequence and current recording key are updated in the same transaction
  /// as the new route, so the sequence cannot be reused after a partial write.
  Future<SavedRoute> createRecording({required String trackerPrefix}) async {
    final normalizedPrefix = trackerPrefix.trim();
    if (normalizedPrefix.isEmpty) {
      throw ArgumentError.value(trackerPrefix, 'trackerPrefix');
    }

    final db = await _database;
    return db.transaction((transaction) async {
      final currentRows = await transaction.query(
        _currentRecordingsTable,
        columns: ['route_id'],
        where: 'tracker_prefix = ?',
        whereArgs: [normalizedPrefix],
      );
      if (currentRows.isNotEmpty) {
        final activeRoute = await _getRoute(
          transaction,
          currentRows.single['route_id']! as String,
        );
        if (activeRoute?.status == SavedRouteStatus.recording) {
          throw StateError(
            'A recording is already active for $normalizedPrefix.',
          );
        }
        await transaction.delete(
          _currentRecordingsTable,
          where: 'tracker_prefix = ?',
          whereArgs: [normalizedPrefix],
        );
      }

      final sequenceRows = await transaction.query(
        _sequencesTable,
        columns: ['next_number'],
        where: 'tracker_prefix = ?',
        whereArgs: [normalizedPrefix],
      );
      final recordingNumber = sequenceRows.isEmpty
          ? 1
          : sequenceRows.single['next_number']! as int;
      await transaction.insert(_sequencesTable, {
        'tracker_prefix': normalizedPrefix,
        'next_number': recordingNumber + 1,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      final now = DateTime.now().toUtc();
      final route = SavedRoute(
        id: '$normalizedPrefix:$recordingNumber',
        recordingNumber: recordingNumber,
        name: 'Rögzítés $recordingNumber',
        trackerPrefix: normalizedPrefix,
        points: const [],
        createdAt: now,
        updatedAt: now,
        colorValue: _colorValueForRecordingNumber(recordingNumber),
        isVisible: false,
        status: SavedRouteStatus.recording,
      );
      await _writeRoute(transaction, route);
      return route;
    });
  }

  /// Returns saved routes, newest first, optionally filtered by tracker.
  Future<List<SavedRoute>> getRoutes({String? trackerPrefix}) async {
    final db = await _database;
    final rows = await db.query(
      _routesTable,
      where: trackerPrefix == null ? null : 'tracker_prefix = ?',
      whereArgs: trackerPrefix == null ? null : [trackerPrefix],
      orderBy: 'created_at DESC, recording_number DESC',
    );
    return List.unmodifiable(rows.map(_routeFromRow));
  }

  /// Returns a saved route by its stable local ID, if present.
  Future<SavedRoute?> getRoute(String id) async {
    return _getRoute(await _database, id);
  }

  /// Returns the persisted current or most recently completed recording ID.
  Future<String?> getCurrentRecordingId(String trackerPrefix) async {
    final db = await _database;
    final rows = await db.query(
      _currentRecordingsTable,
      columns: ['route_id'],
      where: 'tracker_prefix = ?',
      whereArgs: [trackerPrefix],
    );
    return rows.isEmpty ? null : rows.single['route_id']! as String;
  }

  /// Inserts or updates a saved route and its current-recording reference.
  Future<void> saveRoute(SavedRoute route) async {
    final db = await _database;
    await db.transaction((transaction) => _writeRoute(transaction, route));
  }

  /// Replaces a recording's points after a non-empty route download.
  ///
  /// An empty result is ignored so an unsuccessful or empty download cannot
  /// erase points saved by an earlier request.
  Future<SavedRoute?> updateDownloadedRoute({
    required String id,
    required List<TrackerPosition> points,
  }) async {
    if (points.isEmpty) return null;

    final db = await _database;
    return db.transaction((transaction) async {
      final route = await _getRoute(transaction, id);
      if (route == null) {
        throw StateError('Cannot update missing route $id.');
      }

      final updatedRoute = route.copyWith(
        points: points,
        updatedAt: DateTime.now().toUtc(),
        isVisible: true,
      );
      await _writeRoute(transaction, updatedRoute);
      return updatedRoute;
    });
  }

  /// Marks a saved route complete while retaining it as the current route.
  Future<SavedRoute> completeRecording(String id) async {
    final db = await _database;
    return db.transaction((transaction) async {
      final route = await _getRoute(transaction, id);
      if (route == null) {
        throw StateError('Cannot complete missing route $id.');
      }
      if (route.status == SavedRouteStatus.completed) return route;

      final completedRoute = route.copyWith(
        status: SavedRouteStatus.completed,
        updatedAt: DateTime.now().toUtc(),
      );
      await _writeRoute(transaction, completedRoute);
      return completedRoute;
    });
  }

  /// Deletes a saved route and any matching current-recording reference.
  Future<void> deleteRoute(String id) async {
    final db = await _database;
    await db.transaction((transaction) async {
      final route = await _getRoute(transaction, id);
      if (route == null) return;

      await transaction.delete(_routesTable, where: 'id = ?', whereArgs: [id]);
      await transaction.delete(
        _currentRecordingsTable,
        where: 'tracker_prefix = ? AND route_id = ?',
        whereArgs: [route.trackerPrefix, id],
      );
    });
  }

  /// Closes the database connection owned by this repository.
  Future<void> close() async {
    final pending = _databaseFuture;
    if (pending == null) return;
    final db = await pending;
    await db.close();
    if (identical(_databaseFuture, pending)) _databaseFuture = null;
  }

  Future<Database> get _database async {
    final pending = _databaseFuture ??= _openDatabase();
    try {
      return await pending;
    } catch (_) {
      if (identical(_databaseFuture, pending)) _databaseFuture = null;
      rethrow;
    }
  }

  Future<Database> _openDatabase() async {
    final path = databasePath ?? await _defaultDatabasePath();
    final databaseFactory =
        _databaseFactoryOverride ?? _defaultDatabaseFactory();
    return databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _databaseVersion,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE $_routesTable (
              id TEXT PRIMARY KEY,
              tracker_prefix TEXT NOT NULL,
              recording_number INTEGER NOT NULL,
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL,
              status TEXT NOT NULL,
              route_json TEXT NOT NULL,
              UNIQUE (tracker_prefix, recording_number)
            )
          ''');
          await db.execute('''
            CREATE TABLE $_sequencesTable (
              tracker_prefix TEXT PRIMARY KEY,
              next_number INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE $_currentRecordingsTable (
              tracker_prefix TEXT PRIMARY KEY,
              route_id TEXT NOT NULL
            )
          ''');
        },
      ),
    );
  }

  Future<String> _defaultDatabasePath() async {
    if (_usesFfiDatabase) {
      final directory = await getApplicationSupportDirectory();
      return p.join(directory.path, _databaseName);
    }
    return p.join(await sqflite.getDatabasesPath(), _databaseName);
  }

  Future<SavedRoute?> _getRoute(DatabaseExecutor executor, String id) async {
    final rows = await executor.query(
      _routesTable,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : _routeFromRow(rows.single);
  }

  Future<void> _writeRoute(DatabaseExecutor executor, SavedRoute route) async {
    await executor.insert(_routesTable, {
      'id': route.id,
      'tracker_prefix': route.trackerPrefix,
      'recording_number': route.recordingNumber,
      'created_at': route.createdAt.millisecondsSinceEpoch,
      'updated_at': route.updatedAt.millisecondsSinceEpoch,
      'status': route.status.name,
      'route_json': jsonEncode(route.toJson()),
    }, conflictAlgorithm: ConflictAlgorithm.replace);

    if (route.status == SavedRouteStatus.recording) {
      final currentRows = await executor.query(
        _currentRecordingsTable,
        columns: ['route_id'],
        where: 'tracker_prefix = ?',
        whereArgs: [route.trackerPrefix],
      );
      if (currentRows.isNotEmpty &&
          currentRows.single['route_id'] != route.id) {
        throw StateError(
          'A different recording is already active for ${route.trackerPrefix}.',
        );
      }
      await executor.insert(_currentRecordingsTable, {
        'tracker_prefix': route.trackerPrefix,
        'route_id': route.id,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  SavedRoute _routeFromRow(Map<String, Object?> row) {
    final decoded = jsonDecode(row['route_json']! as String);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid saved route database record.');
    }
    return SavedRoute.fromJson(decoded);
  }

  bool get _usesFfiDatabase =>
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux;

  static DatabaseFactory _defaultDatabaseFactory() {
    if (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux) {
      sqfliteFfiInit();
      return databaseFactoryFfi;
    }
    return sqflite.databaseFactory;
  }

  int _colorValueForRecordingNumber(int recordingNumber) {
    // Multiplication by an odd number gives distinct RGB values before wrap.
    final rgb = (recordingNumber * 0x9E3779) & 0x00FFFFFF;
    return 0xFF000000 | rgb;
  }
}

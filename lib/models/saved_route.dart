import 'package:gtracker3/models/tracker_position.dart';

/// Indicates whether a saved route still belongs to an active recording.
enum SavedRouteStatus { recording, completed }

/// A locally saved route and the recording metadata used to manage it.
class SavedRoute {
  /// Creates a saved route after validating its persistent metadata.
  factory SavedRoute({
    required String id,
    required int recordingNumber,
    required String name,
    required String trackerPrefix,
    required List<TrackerPosition> points,
    required DateTime createdAt,
    required DateTime updatedAt,
    required int colorValue,
    required bool isVisible,
    required SavedRouteStatus status,
  }) {
    if (id.trim().isEmpty ||
        name.trim().isEmpty ||
        trackerPrefix.trim().isEmpty) {
      throw ArgumentError(
        'Route ID, name, and tracker prefix must not be empty.',
      );
    }
    if (recordingNumber < 1) {
      throw ArgumentError.value(recordingNumber, 'recordingNumber');
    }
    if (createdAt.isAfter(updatedAt)) {
      throw ArgumentError(
        'Route update time cannot be before its creation time.',
      );
    }
    if (colorValue < 0 || colorValue > 0xFFFFFFFF) {
      throw ArgumentError.value(colorValue, 'colorValue');
    }

    return SavedRoute._(
      id: id,
      recordingNumber: recordingNumber,
      name: name,
      trackerPrefix: trackerPrefix,
      points: List.unmodifiable(points),
      createdAt: createdAt,
      updatedAt: updatedAt,
      colorValue: colorValue,
      isVisible: isVisible,
      status: status,
    );
  }

  const SavedRoute._({
    required this.id,
    required this.recordingNumber,
    required this.name,
    required this.trackerPrefix,
    required this.points,
    required this.createdAt,
    required this.updatedAt,
    required this.colorValue,
    required this.isVisible,
    required this.status,
  });

  /// Stable local key for updating this recording's route.
  final String id;

  /// Increasing recording number used to distinguish recordings.
  final int recordingNumber;

  /// Name displayed for this route in the saved-route list.
  final String name;

  /// Tracker prefix that produced this route.
  final String trackerPrefix;

  /// Geographic points belonging to this recording.
  final List<TrackerPosition> points;

  /// Time the recording was first saved.
  final DateTime createdAt;

  /// Time the route or its metadata was most recently updated.
  final DateTime updatedAt;

  /// ARGB color value assigned to this route.
  final int colorValue;

  /// Whether this route should currently be drawn on the map.
  final bool isVisible;

  /// Whether recording is ongoing or complete.
  final SavedRouteStatus status;

  /// Creates a copy with the supplied route fields replaced.
  SavedRoute copyWith({
    String? id,
    int? recordingNumber,
    String? name,
    String? trackerPrefix,
    List<TrackerPosition>? points,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? colorValue,
    bool? isVisible,
    SavedRouteStatus? status,
  }) {
    return SavedRoute(
      id: id ?? this.id,
      recordingNumber: recordingNumber ?? this.recordingNumber,
      name: name ?? this.name,
      trackerPrefix: trackerPrefix ?? this.trackerPrefix,
      points: points ?? this.points,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      colorValue: colorValue ?? this.colorValue,
      isVisible: isVisible ?? this.isVisible,
      status: status ?? this.status,
    );
  }

  /// Serializes the route for local persistence.
  Map<String, Object?> toJson() => {
    'id': id,
    'recordingNumber': recordingNumber,
    'name': name,
    'trackerPrefix': trackerPrefix,
    'points': [
      for (final point in points)
        {'lat': point.latitude, 'lon': point.longitude},
    ],
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'colorValue': colorValue,
    'isVisible': isVisible,
    'status': status.name,
  };

  /// Parses and validates a route loaded from local persistence.
  factory SavedRoute.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final recordingNumber = json['recordingNumber'];
    final name = json['name'];
    final trackerPrefix = json['trackerPrefix'];
    final rawPoints = json['points'];
    final rawCreatedAt = json['createdAt'];
    final rawUpdatedAt = json['updatedAt'];
    final colorValue = json['colorValue'];
    final isVisible = json['isVisible'];
    final rawStatus = json['status'];

    if (id is! String ||
        recordingNumber is! int ||
        name is! String ||
        trackerPrefix is! String ||
        rawPoints is! List ||
        rawCreatedAt is! String ||
        rawUpdatedAt is! String ||
        colorValue is! int ||
        isVisible is! bool ||
        rawStatus is! String) {
      throw const FormatException('Invalid saved route data.');
    }

    final points = <TrackerPosition>[];
    for (final rawPoint in rawPoints) {
      if (rawPoint is! Map) {
        throw const FormatException('Invalid saved route point.');
      }
      points.add(TrackerPosition.fromJson(Map<String, dynamic>.from(rawPoint)));
    }

    final status = switch (rawStatus) {
      'recording' => SavedRouteStatus.recording,
      'completed' => SavedRouteStatus.completed,
      _ => throw const FormatException('Invalid saved route status.'),
    };

    return SavedRoute(
      id: id,
      recordingNumber: recordingNumber,
      name: name,
      trackerPrefix: trackerPrefix,
      points: points,
      createdAt: DateTime.parse(rawCreatedAt),
      updatedAt: DateTime.parse(rawUpdatedAt),
      colorValue: colorValue,
      isVisible: isVisible,
      status: status,
    );
  }
}

import 'dart:math';

/// Data returned by `status.get`. Missing measurements are represented by null.
class TrackerStatus {
  /// Creates a status snapshot from required and optionally reported values.
  const TrackerStatus({
    required this.gpsEnabled,
    required this.isRecording,
    this.signalStrengthDbm,
    this.batteryPercent,
    this.gpsFix,
    this.gpsSatellites,
    this.gpsCn0DbHz,
  });

  /// Whether GPS is enabled on the tracker.
  final bool gpsEnabled;

  /// Whether continuous recording is active.
  final bool isRecording;

  /// Cellular signal strength in dBm, when available.
  final int? signalStrengthDbm;

  /// Battery charge percentage, when reported by the firmware.
  final int? batteryPercent;

  /// Whether the GPS receiver currently has a position fix.
  final bool? gpsFix;

  /// Number of satellites used or observed by the GPS receiver.
  final int? gpsSatellites;

  /// GPS C/N₀ value reported by the firmware, in dB-Hz.
  final double? gpsCn0DbHz;

  /// Estimated GPS signal quality from 0 to 100.
  int? get gpsStrengthPercent {
    final scores = <double>[];
    final satellites = gpsSatellites;
    if (satellites != null) {
      scores.add((satellites.clamp(0, 10) * 10).toDouble());
    }

    final cn0 = gpsCn0DbHz;
    if (cn0 != null && cn0.isFinite) {
      scores.add(((cn0 - 20) / 20).clamp(0.0, 1.0) * 100);
    }

    if (scores.isEmpty) return null;
    final average =
        scores.reduce((left, right) => left + right) / scores.length;
    return (gpsFix == false ? min(average, 49.0) : average).round();
  }

  /// Parses a status snapshot from the tracker's `status.get` data object.
  factory TrackerStatus.fromJson(Map<String, dynamic> data) {
    return TrackerStatus(
      gpsEnabled: data['gps_enabled'] as bool,
      isRecording: data['recording'] as bool,
      signalStrengthDbm: data['signal_dbm'] as int?,
      batteryPercent: data['battery_percent'] as int?,
      gpsFix: data['gps_fix'] as bool?,
      gpsSatellites: data['gps_satellites'] as int?,
      gpsCn0DbHz: (data['gps_cn0_dbhz'] as num?)?.toDouble(),
    );
  }
}

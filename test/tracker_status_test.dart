import 'package:flutter_test/flutter_test.dart';
import 'package:gtracker3/services/tracker_mqtt.dart';

/// Verifies GPS signal quality calculations for complete and incomplete data.
void main() {
  // Both normalized measurements contribute equally when they are available.
  test('GPS strength averages normalized satellite and C/N0 values', () {
    const status = TrackerStatus(
      gpsEnabled: true,
      isRecording: false,
      gpsFix: true,
      gpsSatellites: 8,
      gpsCn0DbHz: 30,
    );

    expect(status.gpsStrengthPercent, 65);
  });

  // A missing GPS fix must keep the reported quality below the usable range.
  test('GPS strength is capped below 50 percent when there is no fix', () {
    const status = TrackerStatus(
      gpsEnabled: true,
      isRecording: false,
      gpsFix: false,
      gpsSatellites: 10,
      gpsCn0DbHz: 40,
    );

    expect(status.gpsStrengthPercent, 49);
  });

  // The status model has no signal estimate when the firmware reports no data.
  test('GPS strength is unavailable when measurements are missing', () {
    const status = TrackerStatus(
      gpsEnabled: true,
      isRecording: false,
      gpsFix: true,
    );

    expect(status.gpsStrengthPercent, isNull);
  });
}

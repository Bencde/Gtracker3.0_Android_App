/// Stores connection settings supplied at build time.
abstract final class AppSettings {
  /// Hostname of the MQTT broker, supplied with `MQTT_BROKER_HOST`.
  static const mqttBrokerHost = String.fromEnvironment('MQTT_BROKER_HOST');

  /// MQTT account username, supplied with `MQTT_USERNAME`.
  static const mqttUsername = String.fromEnvironment('MQTT_USERNAME');

  /// MQTT account password, supplied with `MQTT_PASSWORD`.
  static const mqttPassword = String.fromEnvironment('MQTT_PASSWORD');

  /// Default topic prefix assigned to the tracker.
  static const trackerPrefix = String.fromEnvironment(
    'TRACKER_PREFIX',
    defaultValue: 'gtracker/01',
  );

  /// Tracker pairing key, supplied with `TRACKER_PAIR_KEY`.
  static const trackerPairKey = String.fromEnvironment('TRACKER_PAIR_KEY');

  /// Fallback MQTT client identifier.
  static const mqttClientId = 'gtracker3-app';

  /// Application identifier included in tracker topics.
  static const mqttAppId = 'gtracker3';

  /// TLS port exposed by the MQTT broker.
  static const mqttPort = 8883;
}

/// Describes an MQTT operation failure and its associated error code.
class TrackerMqttException implements Exception {
  /// Creates an exception for [operation] with the supplied [code].
  const TrackerMqttException(this.operation, this.code);

  /// Name of the MQTT operation that failed.
  final String operation;

  /// Firmware or local error code describing the failure.
  final String code;

  /// Formats the operation and error code for diagnostic output.
  @override
  String toString() => 'TrackerMqttException($operation, $code)';
}

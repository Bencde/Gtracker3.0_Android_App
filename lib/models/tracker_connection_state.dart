/// Represents the broker connection and tracker pairing lifecycle.
enum TrackerConnectionState {
  /// No active broker connection exists.
  disconnected,

  /// A broker connection attempt is in progress.
  connecting,

  /// The broker is connected, but the tracker is not paired.
  brokerConnected,

  /// The tracker pairing request is in progress.
  pairing,

  /// The tracker is paired and accepts commands.
  paired,

  /// The tracker pairing is being released.
  unpairing,
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:gtracker3/models/tracker_connection_state.dart';
import 'package:gtracker3/models/tracker_mqtt_exception.dart';
import 'package:gtracker3/models/tracker_position.dart';
import 'package:gtracker3/models/tracker_status.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

export '../models/tracker_connection_state.dart';
export '../models/tracker_mqtt_exception.dart';
export '../models/tracker_position.dart';
export '../models/tracker_status.dart';

/// Internal shorthand for decoded JSON objects.
typedef _Json = Map<String, dynamic>;

/// Commands are sent to the `<trackerPrefix>/cmd` topic. The firmware sends
/// replies with the original ID to `<trackerPrefix>/reply/<appId>`.
///
/// The `ok` field in a reply is a boolean; failures include an `error` code.
/// Successful `pair` replies contain `session_token` and `lease_s` at the
/// top level. Results of data requests are returned in the `data` object.
class TrackerMqttService {
  /// Maximum time to wait for a GPS fix after enabling the receiver.
  static const _gpsFixTimeout = Duration(seconds: 90);

  /// Maximum time allowed for a session-renewal response.
  static const _sessionRenewResponseTimeout = Duration(seconds: 100);

  /// Creates a service configured for one app identity and MQTT account.
  TrackerMqttService({
    required String username,
    required String password,
    required String clientId,
    required String appId,
    this.port = 8883,
    this.requestTimeout = const Duration(seconds: 10),
    this.positionTimeout = const Duration(seconds: 90),
    SecurityContext? securityContext,
  }) : _username = username,
       _password = password,
       _clientId = clientId,
       _appId = appId,
       _securityContext = securityContext {
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(appId)) {
      throw ArgumentError.value(appId, 'appId', 'Érvénytelen appazonosító.');
    }
  }

  /// TLS port used to connect to the broker.
  final int port;

  /// Default timeout for command replies and subscription acknowledgements.
  final Duration requestTimeout;

  /// Timeout used by position and route requests.
  final Duration positionTimeout;

  // MQTT authentication and identity values are fixed for this service instance.
  final String _username;
  final String _password;
  final String _clientId;
  final String _appId;
  final SecurityContext? _securityContext;
  // Secure randomness prevents request IDs from being predictable.
  final Random _random = Random.secure();

  // Broadcast state updates to any UI or service listeners.
  final _states = StreamController<TrackerConnectionState>.broadcast();

  // Match each in-flight command to its response using the request ID.
  final _pending = <String, Completer<_Json>>{};

  // Active transport, topics, pairing session, and timer state.
  MqttServerClient? _client;
  StreamSubscription<List<MqttReceivedMessage<MqttMessage>>>? _messages;
  Completer<void>? _subscriptionAck;
  String? _commandTopic;
  String? _replyTopic;
  String? _sessionToken;
  Duration? _lease;
  Timer? _renewTimer;
  Timer? _expiryTimer;
  bool _disposed = false;

  TrackerConnectionState _state = TrackerConnectionState.disconnected;

  /// Current connection or pairing lifecycle state.
  TrackerConnectionState get state => _state;

  /// Emits lifecycle changes for subscribers such as the tracker screen.
  Stream<TrackerConnectionState> get connectionStates => _states.stream;

  /// Whether a tracker pairing session is active.
  bool get isPaired => _state == TrackerConnectionState.paired;

  /// Whether the underlying MQTT client is connected to its broker.
  bool get isBrokerConnected =>
      _client?.connectionStatus?.state == MqttConnectionState.connected;

  /// Checks that a tracker prefix matches the supported topic format.
  static bool isValidTrackerPrefix(String trackerPrefix) =>
      RegExp(r'^gtracker/[A-Za-z0-9_-]+$').hasMatch(trackerPrefix);

  /// Connects to the broker using its hostname, such as the deployment Address.
  Future<void> connect(String brokerAddress) async {
    if (_disposed) throw StateError('A service már lezárult.');
    if (_client != null) {
      throw StateError('Már van brokerkapcsolat vagy csatlakozási kísérlet.');
    }
    final host = brokerAddress.trim();
    if (!RegExp(r'^[A-Za-z0-9.-]+$').hasMatch(host)) {
      throw ArgumentError('A broker hostnevét add meg, a port külön mező.');
    }

    final client =
        MqttServerClient.withPort(
            host,
            _clientId,
            port,
            maxConnectionAttempts: 1,
          )
          ..secure = true
          ..securityContext = _securityContext ?? SecurityContext.defaultContext
          ..keepAlivePeriod = 30
          ..disconnectOnNoResponsePeriod = 15
          ..connectTimeoutPeriod = 10000
          ..autoReconnect = false;
    client.setProtocolV311();
    client.onDisconnected = () {
      if (identical(_client, client)) _resetConnection();
    };

    _client = client;
    _setState(TrackerConnectionState.connecting);
    try {
      final status = await client.connect(_username, _password);
      if (!identical(_client, client)) {
        client.disconnect();
        throw const TrackerMqttException('connect', 'cancelled');
      }
      if (status?.state != MqttConnectionState.connected) {
        final code = status?.returnCode?.name ?? 'failed';
        throw TrackerMqttException('connect', code);
      }

      _messages = client.updates!.listen(_handleMessages);
      _setState(TrackerConnectionState.brokerConnected);
    } catch (_) {
      if (identical(_client, client)) await disconnect();
      rethrow;
    }
  }

  /// Disconnects from the MQTT broker. Release the tracker pairing with unpair.
  Future<void> disconnect() async {
    final client = _client;
    _resetConnection();
    client?.disconnect();
  }

  /// Subscribes to tracker replies and establishes a pairing session.
  Future<void> pair({
    required String trackerPrefix,
    required String pairKey,
  }) async {
    final client = _client;
    if (client == null || _state != TrackerConnectionState.brokerConnected) {
      throw StateError('A párosításhoz kész brokerkapcsolat szükséges.');
    }
    if (!isValidTrackerPrefix(trackerPrefix)) {
      throw ArgumentError.value(
        trackerPrefix,
        'trackerPrefix',
        'Pl. gtracker/01.',
      );
    }
    if (pairKey.isEmpty) throw ArgumentError('Add meg a párosítókulcsot.');

    final replyTopic = '$trackerPrefix/reply/$_appId';
    _commandTopic = '$trackerPrefix/cmd';
    _replyTopic = replyTopic;
    _setState(TrackerConnectionState.pairing);

    try {
      // Wait for the SUBACK first because the tracker may reply immediately.
      await _subscribeToReplies(client, replyTopic);
      final reply = await _sendRequest(
        'pair',
        fields: {'app_id': _appId, 'pair_key': pairKey},
        timeout: const Duration(seconds: 60),
      );
      if (!identical(_client, client)) {
        throw const TrackerMqttException('pair', 'disconnected');
      }
      final token = reply['session_token'];
      if (token is! String || token.isEmpty) {
        throw const FormatException(
          'A pair válaszból hiányzik a session_token.',
        );
      }
      final lease = _readLease(reply);
      _sessionToken = token;
      _setState(TrackerConnectionState.paired);
      _startLease(lease);
    } catch (_) {
      if (identical(_client, client)) _clearPairing();
      rethrow;
    }
  }

  /// Releases the tracker while keeping the broker connection open.
  Future<void> unpair() async {
    if (_state == TrackerConnectionState.brokerConnected ||
        _state == TrackerConnectionState.disconnected) {
      return;
    }

    final token = _requirePairing();
    _setState(TrackerConnectionState.unpairing);
    _renewTimer?.cancel();
    try {
      await _sendPaired('unpair', sessionToken: token);
      _clearPairing();
    } catch (_) {
      if (_sessionToken == token) {
        _setState(TrackerConnectionState.paired);
        _scheduleRenewal(requestTimeout);
      }
      rethrow;
    }
  }

  /// Requests and parses the tracker's current status.
  Future<TrackerStatus> requestStatus() async {
    final reply = await _sendPaired(
      'status.get',
      timeout: const Duration(seconds: 60),
    );
    return TrackerStatus.fromJson(_replyData(reply));
  }

  /// Requests the tracker's current GPS position.
  Future<TrackerPosition> askPosition() async {
    final reply = await _sendPaired('position.get', timeout: positionTimeout);
    return TrackerPosition.fromJson(_replyData(reply));
  }

  /// Fetches every page of the tracker's recorded route.
  Future<List<TrackerPosition>> getRecordedRoute() async {
    final sessionToken = _requirePairing();
    final route = <TrackerPosition>[];
    final seenCursors = <String>{};
    String? cursor;

    while (true) {
      final reply = await _sendPaired(
        'route.get',
        fields: cursor == null ? const {} : {'cursor': cursor},
        timeout: positionTimeout,
        sessionToken: sessionToken,
      );
      final data = _replyData(reply);
      final points = data['points'];
      if (points is! List) {
        throw const FormatException('A route válasz points mezője hiányzik.');
      }

      for (final point in points) {
        if (point is! _Json) {
          throw const FormatException('Érvénytelen útvonalpont.');
        }
        route.add(TrackerPosition.fromJson(point));
      }

      final nextCursor = data['next_cursor'];
      if (nextCursor == null) return List.unmodifiable(route);
      if (nextCursor is! String ||
          nextCursor.isEmpty ||
          !seenCursors.add(nextCursor)) {
        throw const FormatException('Érvénytelen útvonal-kurzor.');
      }
      cursor = nextCursor;
    }
  }

  /// Runs the tracker's analog-to-digital converter diagnostic.
  Future<Map<String, dynamic>> runAdcTest() async {
    final reply = await _sendPaired('adc.test');
    return _replyData(reply);
  }

  /// Runs the tracker's sensor diagnostic.
  Future<Map<String, dynamic>> runSensorTest() async {
    final reply = await _sendPaired('sensor.test');
    return _replyData(reply);
  }

  /// Runs the tracker's flash-memory diagnostic.
  Future<Map<String, dynamic>> runFlashTest() async {
    final reply = await _sendPaired('flash.test');
    return _replyData(reply);
  }

  /// Enables GPS and waits for a fix, up to the configured GPS timeout.
  Future<void> turnOnGPS() => _setGps(true, timeout: _gpsFixTimeout);

  /// Disables GPS on the tracker.
  Future<void> turnOffGPS() => _setGps(false);

  /// Requests tracker shutdown and disconnects if the session is unchanged.
  Future<void> turnOffDevice() async {
    final token = _requirePairing();
    await _sendPaired('device.off', sessionToken: token);
    if (_sessionToken == token) await disconnect();
  }

  /// Starts continuous route recording.
  Future<void> startTracking() => _setRecording(true);

  /// Stops continuous route recording.
  Future<void> stopTracking() => _setRecording(false);

  /// Sends the requested GPS enabled state, optionally waiting for a fix.
  Future<void> _setGps(bool enabled, {Duration? timeout}) async {
    await _sendPaired(
      'gps.set',
      fields: {'enabled': enabled},
      timeout: timeout,
    );
  }

  /// Sends the requested continuous-recording state.
  Future<void> _setRecording(bool enabled) async {
    await _sendPaired('recording.set', fields: {'enabled': enabled});
  }

  /// Subscribes to a reply topic and waits for its broker acknowledgement.
  Future<void> _subscribeToReplies(
    MqttServerClient client,
    String topic,
  ) async {
    final ack = Completer<void>();
    _subscriptionAck = ack;
    client.onSubscribed = (receivedTopic) {
      if (receivedTopic == topic && !ack.isCompleted) ack.complete();
    };
    client.onSubscribeFail = (receivedTopic) {
      if (receivedTopic == topic && !ack.isCompleted) {
        ack.completeError(const TrackerMqttException('subscribe', 'denied'));
      }
    };

    try {
      if (client.subscribe(topic, MqttQos.atLeastOnce) == null) {
        throw const TrackerMqttException('subscribe', 'failed');
      }
      await ack.future.timeout(
        requestTimeout,
        onTimeout: () =>
            throw TimeoutException('Nem érkezett SUBACK.', requestTimeout),
      );
    } on TimeoutException {
      // A new connection can retry the subscription from a clean state.
      if (identical(_client, client)) await disconnect();
      rethrow;
    } finally {
      if (identical(_subscriptionAck, ack)) _subscriptionAck = null;
      client.onSubscribed = null;
      client.onSubscribeFail = null;
    }
  }

  /// Returns the active pairing token or rejects operations that need pairing.
  String _requirePairing() {
    final token = _sessionToken;
    if (!isPaired || token == null) {
      throw StateError('Ehhez a művelethez párosítani kell a trackert.');
    }
    return token;
  }

  /// Sends a command with the current pairing token and handles expired sessions.
  Future<_Json> _sendPaired(
    String operation, {
    _Json fields = const {},
    Duration? timeout,
    String? sessionToken,
  }) async {
    final token = sessionToken ?? _requirePairing();
    try {
      final reply = await _sendRequest(
        operation,
        fields: {...fields, 'session_token': token},
        timeout: timeout,
      );
      if (_sessionToken != token) {
        throw TrackerMqttException(operation, 'session_ended');
      }
      return reply;
    } on TrackerMqttException catch (error) {
      if (_sessionToken == token &&
          (error.code == 'invalid_session' ||
              error.code == 'session_expired')) {
        _clearPairing();
      }
      rethrow;
    }
  }

  /// Publishes one command and waits for its matching, validated reply.
  Future<_Json> _sendRequest(
    String operation, {
    _Json fields = const {},
    Duration? timeout,
  }) async {
    final client = _client;
    final topic = _commandTopic;
    if (client == null || topic == null || !isBrokerConnected) {
      throw TrackerMqttException(operation, 'disconnected');
    }

    final id = base64UrlEncode(List.generate(16, (_) => _random.nextInt(256)));
    final payload = MqttClientPayloadBuilder()
      ..addUTF8String(jsonEncode({'id': id, 'op': operation, ...fields}));
    final replyCompleter = Completer<_Json>();
    final wait = timeout ?? requestTimeout;

    // The incoming message completes this Future using its request ID.
    _pending[id] = replyCompleter;
    try {
      client.publishMessage(
        topic,
        MqttQos.atLeastOnce,
        payload.payload!,
        retain: false,
      );
      final reply = await replyCompleter.future.timeout(
        wait,
        onTimeout: () => throw TimeoutException(
          'A tracker nem válaszolt: $operation.',
          wait,
        ),
      );
      final ok = reply['ok'];
      if (ok == false) {
        final code = reply['error'];
        throw TrackerMqttException(
          operation,
          code is String ? code : 'rejected',
        );
      }
      if (ok != true)
        throw const FormatException('Hiányzó vagy hibás ok mező.');
      return reply;
    } finally {
      _pending.remove(id);
    }
  }

  /// Decodes incoming MQTT messages and completes their matching requests.
  void _handleMessages(List<MqttReceivedMessage<MqttMessage>> messages) {
    for (final received in messages) {
      final message = received.payload;
      if (received.topic != _replyTopic ||
          message is! MqttPublishMessage ||
          message.header?.retain == true) {
        continue;
      }

      try {
        final reply = jsonDecode(utf8.decode(message.payload.message));
        if (reply is! _Json) continue;
        final id = reply['id'];
        if (id is! String) continue;
        _pending.remove(id)?.complete(reply);
      } on FormatException {
        // An unparseable message cannot be matched to a request.
      }
    }
  }

  /// Extracts the required `data` object from a successful tracker reply.
  static _Json _replyData(_Json reply) {
    final data = reply['data'];
    if (data is! _Json) {
      throw const FormatException('A válasz data mezője hiányzik.');
    }
    return data;
  }

  /// Parses the reply lease or uses [fallback] when the field is omitted.
  Duration _readLease(_Json reply, {Duration? fallback}) {
    final seconds = reply['lease_s'];
    if (seconds == null && fallback != null) return fallback;
    if (seconds is! int || seconds <= 0) {
      throw const FormatException('A lease_s pozitív egész másodperc legyen.');
    }
    return Duration(seconds: seconds);
  }

  /// Stores a lease and schedules its expiry and first renewal.
  void _startLease(Duration lease) {
    _lease = lease;
    _expiryTimer?.cancel();
    _expiryTimer = Timer(lease, _clearPairing);
    _scheduleRenewal(const Duration(seconds: 60));
  }

  /// Replaces the pending renewal timer with one using [delay].
  void _scheduleRenewal(Duration delay) {
    _renewTimer?.cancel();
    _renewTimer = Timer(delay, () => unawaited(_renewSession()));
  }

  /// Renews the pairing before expiry and retries temporary failures.
  Future<void> _renewSession() async {
    final token = _sessionToken;
    if (token == null || !isPaired) return;
    try {
      final reply = await _sendPaired(
        'session.renew',
        sessionToken: token,
        timeout: _sessionRenewResponseTimeout,
      );
      if (_sessionToken == token && isPaired) {
        _startLease(_readLease(reply, fallback: _lease));
      }
    } catch (_) {
      // Retry transient failures until the original lease expires.
      if (_sessionToken == token && isPaired) _scheduleRenewal(requestTimeout);
    }
  }

  /// Clears pairing data and unsubscribes while preserving a healthy broker link.
  void _clearPairing() {
    final client = _client;
    final topic = _replyTopic;
    _resetPairing('session_ended');
    final brokerConnected = isBrokerConnected;
    _setState(
      brokerConnected
          ? TrackerConnectionState.brokerConnected
          : TrackerConnectionState.disconnected,
    );
    if (brokerConnected && topic != null) client?.unsubscribe(topic);
  }

  /// Cancels session timers and fails all pending requests with [code].
  void _resetPairing(String code) {
    _renewTimer?.cancel();
    _expiryTimer?.cancel();
    _renewTimer = null;
    _expiryTimer = null;
    _lease = null;
    _sessionToken = null;
    _commandTopic = null;
    _replyTopic = null;
    for (final pending in _pending.values) {
      pending.completeError(TrackerMqttException('request', code));
    }
    _pending.clear();
  }

  /// Releases transport resources and returns the service to disconnected state.
  void _resetConnection() {
    _client = null;
    final updates = _messages;
    _messages = null;
    if (updates != null) unawaited(updates.cancel());
    final ack = _subscriptionAck;
    _subscriptionAck = null;
    if (ack != null && !ack.isCompleted) {
      ack.completeError(
        const TrackerMqttException('subscribe', 'disconnected'),
      );
    }
    _resetPairing('disconnected');
    _setState(TrackerConnectionState.disconnected);
  }

  /// Emits [state] only when it differs from the current state.
  void _setState(TrackerConnectionState state) {
    if (_state == state) return;
    _state = state;
    _states.add(state);
  }

  /// Disconnects the client and closes the state stream exactly once.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    try {
      await disconnect();
    } finally {
      await _states.close();
    }
  }
}

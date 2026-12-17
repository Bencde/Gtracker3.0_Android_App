import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import 'package:gtracker3/config/app_settings.dart';
import 'package:gtracker3/features/tracker/widgets/connection_menu.dart';
import 'package:gtracker3/features/tracker/widgets/saved_routes_sheet.dart';
import 'package:gtracker3/features/tracker/widgets/tool_rail.dart';
import 'package:gtracker3/features/tracker/widgets/tracker_controls.dart';
import 'package:gtracker3/features/tracker/widgets/tracker_map_view.dart';
import 'package:gtracker3/features/tracker/widgets/tracker_status_bar.dart';
import 'package:gtracker3/models/diagnostic_test.dart';
import 'package:gtracker3/models/saved_route.dart';
import 'package:gtracker3/services/location_service.dart';
import 'package:gtracker3/services/saved_route_repository.dart';
import 'package:gtracker3/services/tracker_mqtt.dart';

/// Coordinates tracker operations and composes the tracker screen.
class TrackerPage extends StatefulWidget {
  /// Creates the page using the persistent app installation identifier.
  const TrackerPage({super.key, required this.installationId});

  /// Unique identifier used for this app's MQTT client and reply topic.
  final String installationId;

  /// Creates the state that owns the tracker connection and screen data.
  @override
  State<TrackerPage> createState() => _TrackerPageState();
}

class _TrackerPageState extends State<TrackerPage> {
  // Map controller shared with the map view for programmatic camera movement.
  final MapController mapController = MapController();

  // Tracker and UI state are kept here and passed down to presentation widgets.
  bool isConnected = false;
  bool isBrokerConnected = false;
  bool isConnecting = false;
  bool isRecording = false;
  String? _currentRecordingId;
  int? signalStrengthDbm;
  bool? isGpsEnabled;
  bool? gpsFix;
  int? gpsStrengthPercent;
  int? batteryPercent;
  LatLng? trackerPosition;
  LatLng? phonePosition;
  List<SavedRoute> savedRoutes = const [];
  bool _isSavedRoutesLoading = true;
  String? _savedRoutesError;
  bool isLocating = false;
  bool isGpsTogglePending = false;
  bool isStatusRequestPending = false;
  bool isPositionRequestPending = false;
  bool isRouteRequestPending = false;
  bool isRecordingTogglePending = false;
  DiagnosticTest? activeDiagnosticTest;

  // Services and controllers owned by this page state.
  late final TrackerMqttService _mqttService;
  late final SavedRouteRepository _savedRouteRepository;
  final AppLocationService _locationService = const AppLocationService();
  late final TextEditingController _trackerPrefixController;
  late final StreamSubscription<TrackerConnectionState>
  _connectionStateSubscription;

  /// Creates the MQTT service and listens for connection lifecycle updates.
  @override
  void initState() {
    super.initState();
    _mqttService = TrackerMqttService(
      username: AppSettings.mqttUsername,
      password: AppSettings.mqttPassword,
      clientId: widget.installationId,
      appId: widget.installationId,
      port: AppSettings.mqttPort,
    );
    _savedRouteRepository = SavedRouteRepository();
    _trackerPrefixController = TextEditingController(
      text: AppSettings.trackerPrefix,
    );
    unawaited(_loadSavedRoutes());
    _connectionStateSubscription = _mqttService.connectionStates.listen((_) {
      if (!mounted) return;
      setState(() {
        isBrokerConnected = _mqttService.isBrokerConnected;
        isConnected = _mqttService.isPaired;
        if (!isConnected &&
            _mqttService.state != TrackerConnectionState.unpairing) {
          isRecording = false;
        }
      });
    });
  }

  /// Loads persisted route metadata and points for offline map display.
  Future<void> _loadSavedRoutes({bool showLoading = false}) async {
    if (showLoading && mounted) {
      setState(() {
        _isSavedRoutesLoading = true;
        _savedRoutesError = null;
      });
    }

    try {
      final routes = await _savedRouteRepository.getRoutes();
      if (!mounted) return;
      setState(() {
        savedRoutes = routes;
        _isSavedRoutesLoading = false;
        _savedRoutesError = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fitVisibleRoutes();
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _isSavedRoutesLoading = false;
        _savedRoutesError = 'Could not load saved routes: $error';
      });
    } on StateError catch (error) {
      if (!mounted) return;
      setState(() {
        _isSavedRoutesLoading = false;
        _savedRoutesError = 'Could not load saved routes: $error';
      });
    }
  }

  List<SavedRoute> _withSavedRoute(SavedRoute route) {
    final routes = List<SavedRoute>.of(savedRoutes);
    final existingIndex = routes.indexWhere((saved) => saved.id == route.id);
    if (existingIndex == -1) {
      routes.add(route);
    } else {
      routes[existingIndex] = route;
    }
    routes.sort((first, second) {
      final createdOrder = second.createdAt.compareTo(first.createdAt);
      return createdOrder != 0
          ? createdOrder
          : second.recordingNumber.compareTo(first.recordingNumber);
    });
    return List.unmodifiable(routes);
  }

  void _publishSavedRoute(SavedRoute route) {
    if (!mounted) return;
    setState(() => savedRoutes = _withSavedRoute(route));
  }

  /// Fits the map to all currently visible saved route points.
  void _fitVisibleRoutes() {
    final points = [
      for (final route in savedRoutes)
        if (route.isVisible)
          for (final point in route.points)
            LatLng(point.latitude, point.longitude),
    ];
    if (points.isEmpty) return;
    if (points.length == 1) {
      mapController.move(points.single, 16);
    } else {
      mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(points),
          padding: const EdgeInsets.all(32),
          maxZoom: 16,
        ),
      );
    }
  }

  /// Persists an individual route's map visibility.
  Future<void> _setRouteVisibility(SavedRoute route, bool isVisible) async {
    final updatedRoute = route.copyWith(
      isVisible: isVisible,
      updatedAt: DateTime.now().toUtc(),
    );
    try {
      await _savedRouteRepository.saveRoute(updatedRoute);
      _publishSavedRoute(updatedRoute);
      _fitVisibleRoutes();
    } on StateError catch (error) {
      _showMessage('Could not update route visibility: $error');
    } on Exception catch (error) {
      _showMessage('Could not update route visibility: $error');
    }
  }

  /// Deletes a confirmed route and removes its map selection.
  Future<void> _deleteSavedRoute(SavedRoute route) async {
    try {
      await _savedRouteRepository.deleteRoute(route.id);
      if (!mounted) return;
      setState(() {
        savedRoutes = savedRoutes
            .where((saved) => saved.id != route.id)
            .toList(growable: false);
        if (_currentRecordingId == route.id) _currentRecordingId = null;
      });
      _fitVisibleRoutes();
    } on StateError catch (error) {
      _showMessage('Could not delete saved route: $error');
    } on Exception catch (error) {
      _showMessage('Could not delete saved route: $error');
    }
  }

  /// Opens the saved-route list with its visibility and delete actions.
  void showSavedRoutes() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SavedRoutesSheet(
          routes: savedRoutes
              .where((route) => route.points.isNotEmpty)
              .toList(growable: false),
          isLoading: _isSavedRoutesLoading,
          errorMessage: _savedRoutesError,
          onRetry: () async {
            await _loadSavedRoutes(showLoading: true);
            if (sheetContext.mounted) setSheetState(() {});
          },
          onVisibilityChanged: (route, isVisible) async {
            await _setRouteVisibility(route, isVisible);
            if (sheetContext.mounted) setSheetState(() {});
          },
          onDelete: (route) async {
            await _deleteSavedRoute(route);
            if (sheetContext.mounted) setSheetState(() {});
          },
          onClose: () => Navigator.of(sheetContext).pop(),
        ),
      ),
    );
  }

  /// Connects to the broker and pairs with the tracker using [trackerPrefix].
  ///
  /// Returns a user-facing error when connection or pairing fails.
  Future<String?> connectTracker(String trackerPrefix) async {
    if (isConnecting || isBrokerConnected) return null;
    if (!TrackerMqttService.isValidTrackerPrefix(trackerPrefix)) {
      return 'Invalid tracker prefix. Use a value like gtracker/01.';
    }
    final missingSettings = <String>[
      if (AppSettings.mqttBrokerHost.trim().isEmpty) 'MQTT_BROKER_HOST',
      if (AppSettings.mqttUsername.trim().isEmpty) 'MQTT_USERNAME',
      if (AppSettings.mqttPassword.trim().isEmpty) 'MQTT_PASSWORD',
      if (AppSettings.trackerPairKey.trim().isEmpty) 'TRACKER_PAIR_KEY',
    ];
    if (missingSettings.isNotEmpty) {
      return 'Missing tracker configuration: ${missingSettings.join(', ')}. '
          'See docs/development.md.';
    }

    setState(() => isConnecting = true);

    try {
      await _mqttService.connect(AppSettings.mqttBrokerHost);
      await _mqttService.pair(
        trackerPrefix: trackerPrefix,
        pairKey: AppSettings.trackerPairKey,
      );
      if (mounted) {
        setState(() {
          isBrokerConnected = _mqttService.isBrokerConnected;
          isConnected = _mqttService.isPaired;
        });
        Navigator.of(context).pop();
        unawaited(requestTrackerStatus());
      }
      return null;
    } on ArgumentError catch (error) {
      if (_mqttService.isBrokerConnected) {
        await _mqttService.disconnect();
      }
      return 'Invalid MQTT configuration: $error';
    } on Exception catch (error) {
      if (_mqttService.isBrokerConnected) {
        await _mqttService.disconnect();
      }
      return 'Could not connect or pair tracker: $error';
    } finally {
      if (mounted) setState(() => isConnecting = false);
    }
  }

  /// Releases the tracker pairing and disconnects from the MQTT broker.
  Future<void> disconnectTracker() async {
    try {
      if (_mqttService.isPaired) await _mqttService.unpair();
      await _mqttService.disconnect();
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Could not disconnect from MQTT broker: $error'),
          ),
        );
    }
  }

  /// Fetches tracker telemetry and updates the screen's status values.
  Future<void> requestTrackerStatus() async {
    if (!isConnected || isStatusRequestPending || isRecordingTogglePending) {
      return;
    }
    setState(() => isStatusRequestPending = true);

    try {
      final status = await _mqttService.requestStatus();
      if (!mounted) return;
      setState(() {
        signalStrengthDbm = status.signalStrengthDbm;
        isGpsEnabled = status.gpsEnabled;
        gpsFix = status.gpsFix;
        gpsStrengthPercent = status.gpsStrengthPercent;
        batteryPercent = status.batteryPercent;
        isRecording = status.isRecording;
      });
      try {
        await _synchronizeRecordingRoute(
          _trackerPrefixController.text,
          status.isRecording,
        );
      } on Exception catch (error) {
        _showMessage('Could not restore the saved recording: $error');
      }
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Could not get tracker status: $error')),
        );
    } finally {
      if (mounted) setState(() => isStatusRequestPending = false);
    }
  }

  /// Matches the persisted recording ID to the tracker's reported state.
  Future<void> _synchronizeRecordingRoute(
    String trackerPrefix,
    bool trackerIsRecording,
  ) async {
    final normalizedPrefix = trackerPrefix.trim();
    if (normalizedPrefix.isEmpty) {
      throw StateError('A tracker prefix is required to restore recording.');
    }

    final routeId = await _savedRouteRepository.getCurrentRecordingId(
      normalizedPrefix,
    );
    final route = routeId == null
        ? null
        : await _savedRouteRepository.getRoute(routeId);

    if (trackerIsRecording) {
      if (route?.status == SavedRouteStatus.recording) {
        _currentRecordingId = route!.id;
        _publishSavedRoute(route);
      } else {
        final recoveredRoute = await _savedRouteRepository.createRecording(
          trackerPrefix: normalizedPrefix,
        );
        _currentRecordingId = recoveredRoute.id;
        _publishSavedRoute(recoveredRoute);
      }
      return;
    }

    if (route?.status == SavedRouteStatus.recording) {
      final completedRoute = await _savedRouteRepository.completeRecording(
        route!.id,
      );
      _currentRecordingId = completedRoute.id;
      _publishSavedRoute(completedRoute);
    } else {
      _currentRecordingId = route?.id;
      if (route != null) _publishSavedRoute(route);
    }
  }

  /// Runs the sensor diagnostic and displays its formatted response.
  Future<void> runSensorTest() => _runDiagnosticTest(
    test: DiagnosticTest.sensor,
    title: 'Sensor test',
    run: _mqttService.runSensorTest,
  );

  /// Runs the flash diagnostic and displays its formatted response.
  Future<void> runFlashTest() => _runDiagnosticTest(
    test: DiagnosticTest.flash,
    title: 'Flash test',
    run: _mqttService.runFlashTest,
  );

  /// Runs the ADC diagnostic and displays its formatted response.
  Future<void> runAdcTest() => _runDiagnosticTest(
    test: DiagnosticTest.adc,
    title: 'ADC test',
    run: _mqttService.runAdcTest,
  );

  /// Builds readable rows for diagnostic values and nested sensor details.
  Widget _diagnosticResultContent(
    BuildContext context,
    DiagnosticTest test,
    Map<String, dynamic> result,
  ) {
    if (test != DiagnosticTest.adc &&
        test != DiagnosticTest.sensor &&
        test != DiagnosticTest.flash) {
      return SelectableText(const JsonEncoder.withIndent('  ').convert(result));
    }

    if (result.isEmpty) return const Text('No values returned.');

    final theme = Theme.of(context);
    final rows = <Widget>[];
    for (final entry in result.entries) {
      if (test == DiagnosticTest.sensor &&
          entry.key == 'diagnostics' &&
          entry.value is Map) {
        rows.add(
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Diagnostics', style: theme.textTheme.titleSmall),
            ),
          ),
        );
        for (final diagnostic in (entry.value as Map).entries) {
          rows.add(
            _diagnosticResultRow(
              theme,
              test,
              diagnostic.key.toString(),
              diagnostic.value,
            ),
          );
        }
      } else {
        rows.add(_diagnosticResultRow(theme, test, entry.key, entry.value));
      }
    }

    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }

  /// Renders one diagnostic field as a label and formatted value.
  Widget _diagnosticResultRow(
    ThemeData theme,
    DiagnosticTest test,
    String key,
    Object? value,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            _diagnosticFieldLabel(test, key),
            style: theme.textTheme.bodyMedium,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            _diagnosticFieldValue(test, key, value),
            textAlign: TextAlign.end,
            style: theme.textTheme.titleMedium,
          ),
        ),
      ],
    ),
  );

  /// Maps known firmware field names to user-facing diagnostic labels.
  String _diagnosticFieldLabel(DiagnosticTest test, String key) =>
      switch ((test, key)) {
        (DiagnosticTest.adc, 'raw') => 'Raw ADC value',
        (DiagnosticTest.adc, 'adc_voltage_v') => 'ADC voltage',
        (DiagnosticTest.adc, 'battery_voltage_v') => 'Battery voltage',
        (DiagnosticTest.sensor, 'sensor') => 'Sensor',
        (DiagnosticTest.sensor, 'temperature_c') => 'Temperature',
        (DiagnosticTest.sensor, 'humidity_percent') => 'Humidity',
        (DiagnosticTest.sensor, 'pressure_pa') => 'Pressure',
        (DiagnosticTest.sensor, 'mode') => 'Mode',
        (DiagnosticTest.sensor, 'sleep_ok') => 'Sleep check',
        (DiagnosticTest.flash, 'jedec_id') => 'JEDEC ID',
        (DiagnosticTest.flash, 'address') => 'Address',
        (DiagnosticTest.flash, 'read_ok') => 'Read test',
        (DiagnosticTest.flash, 'write_readback_ok') => 'Write/read-back test',
        _ =>
          key
              .split('_')
              .map(
                (word) => word.isEmpty
                    ? word
                    : '${word[0].toUpperCase()}${word.substring(1)}',
              )
              .join(' '),
      };

  /// Adds units and readable status text to diagnostic values.
  String _diagnosticFieldValue(DiagnosticTest test, String key, Object? value) {
    if (value == null) return '—';
    if (test == DiagnosticTest.adc && key.endsWith('_v') && value is num) {
      return '$value V';
    }
    if (test == DiagnosticTest.sensor &&
        key == 'temperature_c' &&
        value is num) {
      return '$value °C';
    }
    if (test == DiagnosticTest.sensor &&
        key == 'humidity_percent' &&
        value is num) {
      return '$value%';
    }
    if (test == DiagnosticTest.sensor && key == 'pressure_pa' && value is num) {
      return '$value Pa';
    }
    if (test == DiagnosticTest.sensor && key == 'sleep_ok' && value is bool) {
      return value ? 'OK' : 'Not OK';
    }
    if (test == DiagnosticTest.flash &&
        (key == 'read_ok' || key == 'write_readback_ok') &&
        value is bool) {
      return value ? 'Passed' : 'Failed';
    }
    if (value is Map || value is List) {
      return const JsonEncoder.withIndent('  ').convert(value);
    }
    return value.toString();
  }

  /// Runs one diagnostic at a time and presents its result or failure.
  Future<void> _runDiagnosticTest({
    required DiagnosticTest test,
    required String title,
    required Future<Map<String, dynamic>> Function() run,
  }) async {
    if (!isConnected || activeDiagnosticTest != null) return;
    setState(() => activeDiagnosticTest = test);
    try {
      final result = await run();
      if (!mounted) return;
      unawaited(
        showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text('$title result'),
            content: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.6,
              ),
              child: SingleChildScrollView(
                child: _diagnosticResultContent(dialogContext, test, result),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      );
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('$title failed: $error')));
    } finally {
      if (mounted) setState(() => activeDiagnosticTest = null);
    }
  }

  /// Toggles tracker GPS and refreshes the status after enabling it.
  Future<void> toggleGps() async {
    if (isGpsTogglePending) return;
    final enableGps = isGpsEnabled != true;
    setState(() => isGpsTogglePending = true);

    try {
      if (enableGps) {
        await _mqttService.turnOnGPS();
      } else {
        await _mqttService.turnOffGPS();
      }
      if (!mounted) return;
      setState(() {
        isGpsEnabled = enableGps;
        if (enableGps) {
          gpsFix = null;
          gpsStrengthPercent = null;
        }
      });
      if (enableGps) unawaited(requestTrackerStatus());
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Could not toggle GPS: $error')));
    } finally {
      if (mounted) setState(() => isGpsTogglePending = false);
    }
  }

  /// Confirms the shutdown request before sending it to the tracker.
  Future<void> confirmTurnOffTracker() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Turn off tracker?'),
        content: const Text(
          'Are you sure you want to turn off the connected tracker?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Yes'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await _mqttService.turnOffDevice();
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Could not turn off tracker: $error')),
        );
    }
  }

  /// Requests a single tracker position and centers the map on it.
  Future<void> requestSinglePosition() async {
    if (!isConnected || isPositionRequestPending || isRecording) return;
    setState(() => isPositionRequestPending = true);

    try {
      final position = await _mqttService.askPosition();
      if (!mounted) return;
      final point = LatLng(position.latitude, position.longitude);
      setState(() => trackerPosition = point);
      mapController.move(point, 16);
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Could not get tracker position: $error')),
        );
    } finally {
      if (mounted) setState(() => isPositionRequestPending = false);
    }
  }

  /// Loads the full recorded route and adjusts the map to fit its points.
  Future<void> requestRecordedRoute({bool isFinal = false}) async {
    if (!isConnected ||
        isRouteRequestPending ||
        (isRecordingTogglePending && !isFinal)) {
      return;
    }
    setState(() => isRouteRequestPending = true);

    try {
      final points = await _mqttService.getRecordedRoute();
      if (!mounted) return;
      if (points.isEmpty) {
        _showMessage('No recorded route is available.');
        return;
      }

      if (_currentRecordingId == null) {
        await _synchronizeRecordingRoute(
          _trackerPrefixController.text,
          isFinal ? false : isRecording,
        );
      }
      final recordingId = _currentRecordingId;
      if (recordingId == null) {
        throw const FormatException(
          'No saved recording is available for this route.',
        );
      }
      final savedRoute = await _savedRouteRepository.updateDownloadedRoute(
        id: recordingId,
        points: points,
      );
      if (savedRoute == null) {
        _showMessage('No recorded route is available.');
        return;
      }

      if (!mounted) return;
      setState(() {
        savedRoutes = _withSavedRoute(savedRoute);
        if (savedRoute.points.isNotEmpty) {
          final lastPoint = savedRoute.points.last;
          trackerPosition = LatLng(lastPoint.latitude, lastPoint.longitude);
        }
      });
      _fitVisibleRoutes();
    } on StateError catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Could not load or save recorded route: $error'),
          ),
        );
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Could not load or save recorded route: $error'),
          ),
        );
    } finally {
      if (mounted) setState(() => isRouteRequestPending = false);
    }
  }

  /// Retrieves the phone's location and moves the map to that position.
  Future<void> goToPhoneLocation() async {
    if (isLocating) return;
    setState(() => isLocating = true);

    try {
      final position = await _locationService.getCurrentLocation();
      if (!mounted) return;
      if (position == null) return;
      setState(() => phonePosition = position);
      mapController.move(position, 16);
    } on LocationRequestException catch (error) {
      _showMessage(error.message);
    } on Exception catch (error) {
      _showMessage('Could not get your location: $error');
    } finally {
      if (mounted) setState(() => isLocating = false);
    }
  }

  /// Replaces the current snackbar with a message for the user.
  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Starts or stops continuous tracker recording.
  Future<void> toggleRecording() async {
    if (!isConnected ||
        isRecordingTogglePending ||
        isStatusRequestPending ||
        isRouteRequestPending) {
      return;
    }
    final shouldStart = !isRecording;
    setState(() => isRecordingTogglePending = true);

    try {
      if (shouldStart) {
        await _mqttService.startTracking();
        if (!mounted) return;
        setState(() => isRecording = true);
        _currentRecordingId = null;
        try {
          final route = await _savedRouteRepository.createRecording(
            trackerPrefix: _trackerPrefixController.text,
          );
          _currentRecordingId = route.id;
          _publishSavedRoute(route);
        } on Exception catch (error) {
          _showMessage(
            'Recording started, but its local ID could not be saved: $error',
          );
        }
      } else {
        await _mqttService.stopTracking();
        if (!mounted) return;
        await requestRecordedRoute(isFinal: true);
        if (!mounted) return;
        setState(() => isRecording = false);
        try {
          final routeId = _currentRecordingId;
          if (routeId == null) {
            await _synchronizeRecordingRoute(
              _trackerPrefixController.text,
              false,
            );
          } else {
            final route = await _savedRouteRepository.completeRecording(
              routeId,
            );
            _currentRecordingId = route.id;
            _publishSavedRoute(route);
          }
        } on Exception catch (error) {
          _showMessage(
            'Recording stopped, but its saved state could not be updated: '
            '$error',
          );
        }
      }
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Could not ${shouldStart ? 'start' : 'stop'} recording: $error',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => isRecordingTogglePending = false);
    }
  }

  /// Opens the connection sheet and keeps its transient form state in sync.
  void showConnectionMenu() {
    var sheetIsConnecting = false;
    var sheetIsBrokerConnected = isBrokerConnected;
    var sheetIsTrackerConnected = isConnected;
    String? connectionError;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.48,
        minChildSize: 0.35,
        maxChildSize: 1,
        builder: (context, scrollController) => StatefulBuilder(
          builder: (sheetContext, setSheetState) => ConnectionMenu(
            isBrokerConnected: sheetIsBrokerConnected,
            isTrackerConnected: sheetIsTrackerConnected,
            isConnecting: sheetIsConnecting,
            connectionError: connectionError,
            trackerPrefixController: _trackerPrefixController,
            onConnect: (trackerPrefix) async {
              setSheetState(() {
                sheetIsConnecting = true;
                connectionError = null;
              });
              final error = await connectTracker(trackerPrefix);
              if (!sheetContext.mounted) return;
              setSheetState(() {
                sheetIsConnecting = false;
                sheetIsBrokerConnected = _mqttService.isBrokerConnected;
                sheetIsTrackerConnected = _mqttService.isPaired;
                connectionError = error;
              });
            },
            onDisconnect: () async {
              await disconnectTracker();
              if (!sheetContext.mounted) return;
              setSheetState(() {
                sheetIsBrokerConnected = _mqttService.isBrokerConnected;
                sheetIsTrackerConnected = _mqttService.isPaired;
              });
            },
            scrollController: scrollController,
          ),
        ),
      ),
    );
  }

  /// Cancels listeners and releases all resources owned by this page.
  @override
  void dispose() {
    unawaited(_connectionStateSubscription.cancel());
    unawaited(_mqttService.dispose());
    unawaited(_savedRouteRepository.close());
    _trackerPrefixController.dispose();
    super.dispose();
  }

  /// Builds the status header, map actions, map, and bottom controls.
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final statusBar = TrackerStatusBar(
      isConnected: isConnected,
      signalStrengthDbm: signalStrengthDbm,
      isGpsEnabled: isGpsEnabled,
      gpsFix: gpsFix,
      gpsStrengthPercent: gpsStrengthPercent,
      batteryPercent: batteryPercent,
    );
    final mapPanel = Column(
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              TrackerMapView(
                mapController: mapController,
                trackerPosition: trackerPosition,
                phonePosition: phonePosition,
                savedRoutes: savedRoutes,
              ),
              Positioned(
                left: 12,
                top: 12,
                bottom: 12,
                width: 56,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ToolRail(
                    actions: [
                      IconButton(
                        onPressed: showSavedRoutes,
                        tooltip: 'Saved routes',
                        icon: const Icon(Icons.route_rounded),
                      ),
                      const Divider(height: 16, indent: 12, endIndent: 12),
                      if (isConnected &&
                          (isRecording || _currentRecordingId != null))
                        IconButton.filledTonal(
                          onPressed:
                              isRouteRequestPending || isRecordingTogglePending
                              ? null
                              : requestRecordedRoute,
                          tooltip: isRouteRequestPending
                              ? 'Loading saved route'
                              : 'Load saved route',
                          icon: isRouteRequestPending
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.download_rounded),
                        ),
                      IconButton(
                        onPressed:
                            isConnected &&
                                !isStatusRequestPending &&
                                !isRecordingTogglePending
                            ? requestTrackerStatus
                            : null,
                        tooltip: isStatusRequestPending
                            ? 'Requesting status'
                            : 'Request status',
                        icon: isStatusRequestPending
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.sync_rounded),
                      ),
                      IconButton(
                        onPressed: isConnected && activeDiagnosticTest == null
                            ? runSensorTest
                            : null,
                        tooltip: activeDiagnosticTest == DiagnosticTest.sensor
                            ? 'Testing sensor'
                            : 'Sensor test',
                        icon: activeDiagnosticTest == DiagnosticTest.sensor
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.sensors_rounded),
                      ),
                      IconButton(
                        onPressed: isConnected && activeDiagnosticTest == null
                            ? runFlashTest
                            : null,
                        tooltip: activeDiagnosticTest == DiagnosticTest.flash
                            ? 'Testing flash'
                            : 'Flash test',
                        icon: activeDiagnosticTest == DiagnosticTest.flash
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.memory_rounded),
                      ),
                      IconButton(
                        onPressed: isConnected && activeDiagnosticTest == null
                            ? runAdcTest
                            : null,
                        tooltip: activeDiagnosticTest == DiagnosticTest.adc
                            ? 'Testing ADC'
                            : 'ADC test',
                        icon: activeDiagnosticTest == DiagnosticTest.adc
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.show_chart_rounded),
                      ),
                      const Divider(height: 16, indent: 12, endIndent: 12),
                      IconButton(
                        onPressed: !isConnected || isGpsTogglePending
                            ? null
                            : toggleGps,
                        tooltip: !isConnected
                            ? 'Connect tracker to use GPS'
                            : isGpsTogglePending
                            ? 'Toggling GPS'
                            : isGpsEnabled == true
                            ? 'Turn GPS off'
                            : 'Turn GPS on',
                        icon: isGpsTogglePending
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(switch (isGpsEnabled) {
                                true => Icons.gps_off_rounded,
                                false => Icons.gps_fixed_rounded,
                                null => Icons.gps_not_fixed_rounded,
                              }),
                      ),
                      IconButton(
                        onPressed: isConnected
                            ? () async {
                                await confirmTurnOffTracker();
                              }
                            : null,
                        tooltip: 'Turn off tracker',
                        icon: const Icon(Icons.power_settings_new_rounded),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                right: 12,
                bottom: 12,
                child: FloatingActionButton(
                  onPressed: showConnectionMenu,
                  tooltip: 'Manage connection',
                  child: const Icon(Icons.add_rounded),
                ),
              ),
              Positioned(
                right: 80,
                bottom: 20,
                child: FloatingActionButton.small(
                  onPressed: isLocating ? null : goToPhoneLocation,
                  tooltip: 'Show my location',
                  child: isLocating
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location_rounded),
                ),
              ),
            ],
          ),
        ),
        const MapAttribution(),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.near_me_rounded, color: colors.primary),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'GPStracker3.0',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final statusMaxHeight = (constraints.maxHeight - 200)
                .clamp(0.0, constraints.maxHeight * 0.45)
                .toDouble();

            return Column(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: statusMaxHeight),
                  child: SingleChildScrollView(child: statusBar),
                ),
                Expanded(child: mapPanel),
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: TrackerControls(
        isConnected: isConnected,
        isRecording: isRecording,
        isRecordingTogglePending: isRecordingTogglePending,
        isRouteRequestPending: isRouteRequestPending,
        isPositionRequestPending: isPositionRequestPending,
        onPosition: requestSinglePosition,
        onRecording: toggleRecording,
      ),
    );
  }
}

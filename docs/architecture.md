# GPStracker3 Architecture

This document describes the current implementation and its main runtime data
flows. It is an application architecture overview, not a specification of the
tracker firmware.

## High-level structure

```mermaid
flowchart TD
    Entry[main.dart] --> Identity[app_identity.dart]
    Entry --> Root[app.dart / MyApp]
    Root --> Page[TrackerPage]
    Page --> Widgets[Tracker presentation widgets]
    Page --> Mqtt[TrackerMqttService]
    Page --> Location[AppLocationService]
    Mqtt --> Broker[MQTT broker over TLS]
    Broker --> Tracker[GPS tracker firmware]
    Location --> OS[Device location APIs]
    Page --> Map[TrackerMapView]
    Map --> Tiles[OpenStreetMap tile service]
```

## Source layout

```text
lib/
  main.dart
  app.dart
  config/
    app_settings.dart
  features/tracker/
    tracker_page.dart
    widgets/
  models/
  services/
```

- `main.dart` initializes Flutter, loads the persistent installation ID, and
  launches the root widget.
- `app.dart` configures the app theme and starts `TrackerPage`.
- `config/app_settings.dart` contains non-secret defaults and reads
  deployment-specific settings from compile-time environment defines.
- `features/tracker/tracker_page.dart` currently owns tracker screen state,
  user actions, and composition of the screen.
- `features/tracker/widgets/` contains mostly presentational widgets that
  receive state and callbacks from the page.
- `models/` defines typed tracker data, connection states, diagnostic types,
  and MQTT errors.
- `services/` contains MQTT communication, phone location access, and
  installation identity persistence.

## Runtime startup

1. `main()` calls `WidgetsFlutterBinding.ensureInitialized()`.
2. `loadInstallationId()` reads the ID from shared preferences or creates and
   persists a new random identifier.
3. `MyApp` builds the Material application and passes the ID to `TrackerPage`.
4. `TrackerPage.initState()` constructs `TrackerMqttService`, initializes the
   tracker-prefix text controller, and subscribes to connection state changes.
5. On state events, the page reads the service's current broker and pairing
   state and calls `setState()` to refresh the UI.

## Tracker connection and request flow

```mermaid
sequenceDiagram
    participant UI as TrackerPage
    participant Service as TrackerMqttService
    participant Broker as MQTT broker
    participant Device as Tracker firmware
    UI->>Service: connect(host)
    Service->>Broker: TLS MQTT connect
    UI->>Service: pair(prefix, key)
    Service->>Broker: subscribe to reply topic
    Broker-->>Service: subscription acknowledgement
    Service->>Broker: publish pair command
    Broker->>Device: deliver pair command
    Device-->>Broker: publish reply with request ID
    Broker-->>Service: deliver reply
    Service-->>UI: paired state event
```

The service sends commands to the tracker's command topic and listens on the
app-specific reply topic. Each command contains a request ID. The service keeps
a `Completer` for each in-flight request and completes the matching one when a
reply with that ID arrives. A timeout or an error response completes the
operation with an error instead.

Paired commands include a session token. The service tracks the session lease,
schedules renewal, and clears pairing state when the session expires or the
connection is reset. Route retrieval follows the firmware's cursor until no
next cursor is returned, then returns an unmodifiable list of positions.

## State and presentation

`TrackerPage` is currently both the screen coordinator and the owner of mutable
screen state. It tracks connection, status measurements, positions, route data,
and pending operations. It passes those values and callbacks to widgets such as
`TrackerStatusBar`, `TrackerControls`, `ConnectionMenu`, `ToolRail`, and
`TrackerMapView`.

The child widgets do not directly call the MQTT service. They invoke callbacks
provided by the page. The page starts asynchronous operations, updates its
state on success, and shows errors using a `SnackBar` or dialog.

There is currently no separate controller, repository, or state-management
package. Introducing one is a possible future change if the state becomes
difficult to maintain or needs to be shared across screens.

## Models and validation

Tracker JSON is parsed at the service boundary and converted to typed models:

- `TrackerStatus.fromJson()` creates a status snapshot.
- `TrackerPosition.fromJson()` validates numeric coordinates and geographic
  bounds.
- `TrackerConnectionState` represents the service lifecycle.
- `TrackerMqttException` carries the failed operation and error code.

Optional firmware measurements use nullable types because a tracker response
may omit them. Invalid protocol data raises a format error rather than being
silently treated as a valid measurement.

## Phone location and map

`AppLocationService` uses Geolocator to check device location services and
permissions, then requests a high-accuracy position with a timeout. It returns
a `LatLng` for the page to store and pass to the map widget.

`TrackerMapView` renders the OpenStreetMap tile layer, tracker and phone
markers, and the recorded-route polyline. The page owns the `MapController` and
uses it to move or fit the map after position and route requests.

## Resource lifecycle

`TrackerPage.initState()` creates the MQTT service and subscribes to its state
stream. In `dispose()`, it cancels that subscription, disposes the MQTT service,
and disposes the text controller. The MQTT service cancels timers and
subscriptions, resets pending requests, disconnects, and closes its state
stream.

After awaiting an asynchronous operation, the page checks `mounted` before
updating the widget tree. The connection sheet similarly checks its own
`BuildContext` before updating its local state.

## Configuration and security boundaries

Broker credentials and the tracker pairing key are supplied as compile-time
environment defines rather than stored in source. Anything compiled into a
client application can still be extracted from its distributed binary. Do not
treat a broker password or pairing key in a Flutter client as a secret.
Production deployments should use short-lived credentials, a provisioning
mechanism, or a backend-mediated authentication design appropriate to the
system.

The MQTT transport is configured for TLS. The tracker protocol, topic naming,
session behavior, and supported commands must remain compatible with the
firmware.

## Verification

- `test/tracker_status_test.dart` checks GPS signal quality calculations.
- `test/widget_test.dart` checks disconnected control states, map panning, and
  rejection of an invalid tracker prefix.
- `flutter analyze` checks Dart code for static issues.
- `flutter test` runs the automated Flutter tests.

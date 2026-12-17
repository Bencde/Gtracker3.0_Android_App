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
    Page --> Routes[SavedRouteRepository]
    Mqtt --> Broker[MQTT broker over TLS]
    Broker --> Tracker[GPS tracker firmware]
    Location --> OS[Device location APIs]
    Page --> Map[TrackerMapView]
    Map --> Tiles[OpenStreetMap tile service]
    Routes --> SQLite[(Local SQLite database)]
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
      saved_routes_sheet.dart
      tracker_map_view.dart
  models/
    saved_route.dart
  services/
    saved_route_repository.dart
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
- `models/` defines typed tracker data, saved routes, connection states,
  diagnostic types, and MQTT errors.
- `services/` contains MQTT communication, phone location access, installation
  identity persistence, and the saved-route repository.

## Runtime startup

1. `main()` calls `WidgetsFlutterBinding.ensureInitialized()`.
2. `loadInstallationId()` reads the ID from shared preferences or creates and
   persists a new random identifier.
3. `MyApp` builds the Material application and passes the ID to `TrackerPage`.
4. `TrackerPage.initState()` constructs `TrackerMqttService` and
   `SavedRouteRepository`, initializes the tracker-prefix text controller, and
   subscribes to connection state changes. It also loads locally saved routes
   for the map and saved-route list.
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
- `SavedRoute` contains route points and local recording metadata, including
  its sequence number, tracker prefix, color, visibility, and recording status.

Optional firmware measurements use nullable types because a tracker response
may omit them. Invalid protocol data raises a format error rather than being
silently treated as a valid measurement.

## Saved route storage

`SavedRouteRepository` stores route records, route-number sequences, and current
recording IDs in a local SQLite database. It allocates recording numbers per
tracker, persists each recording's points, color, visibility, and status, and
provides create, read, update, completion, and delete operations. Recording
creation updates the sequence and current ID in the same database transaction.
The repository uses the native SQLite plugin on mobile platforms and SQLite
FFI on Windows and Linux.

`TrackerPage` creates a local route record after a successful recording start
and reconciles its saved recording ID with the tracker status after pairing or
status requests. A non-empty route download replaces the point list for that
recording while preserving its ID and color; repeated downloads update that
same record, and empty downloads leave previously saved points unchanged.
After recording stops, the page performs a final route download and marks the
record complete. The current route ID remains available so the download can
be retried later. The recording ID is assigned by the app; the tracker route
response itself does not provide a recording ID, so correct association
depends on the firmware returning the route for the current or most recently
completed recording.

`SavedRoutesSheet` shows downloaded routes, lets the user toggle each route's
map visibility, and asks for confirmation before deleting one. `TrackerMapView`
draws all visible routes as separate polylines using their persisted colors.
When route selection changes or routes are loaded, the page fits the map to
the visible route points.

## Phone location and map

`AppLocationService` uses Geolocator to check device location services and
permissions, then requests a high-accuracy position with a timeout. It returns
a `LatLng` for the page to store and pass to the map widget.

`TrackerMapView` renders the OpenStreetMap tile layer, tracker and phone
markers, and a separate colored polyline for each visible saved route. The page
owns the `MapController` and uses it to move or fit the map after position and
route-selection changes.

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

Broker credentials and the tracker pairing key are supplied from a local,
Git-ignored JSON file as compile-time environment defines rather than stored in
tracked source. Anything compiled into a client application can still be
extracted from its distributed binary. Do not treat a broker password or
pairing key in a Flutter client as a secret. Production deployments should use
short-lived credentials, a provisioning mechanism, or a backend-mediated
authentication design appropriate to the system.

The MQTT transport is configured for TLS. The tracker protocol, topic naming,
session behavior, and supported commands must remain compatible with the
firmware.

## Verification

- `test/tracker_status_test.dart` checks GPS signal quality calculations.
- `test/widget_test.dart` checks disconnected control states, map panning, and
  rejection of an invalid tracker prefix.
- `test/saved_route_test.dart` checks saved-route serialization and validation.
- `test/saved_route_repository_test.dart` checks numbered recording creation,
  repeated and empty downloads, route visibility and persistence, completion,
  and deletion.
- `test/saved_routes_sheet_test.dart` checks visibility changes, empty state,
  and confirmed or cancelled deletion.
- `test/tracker_map_view_test.dart` checks that all visible routes use their
  saved colors and hidden routes are not drawn.
- `flutter analyze` checks Dart code for static issues.
- `flutter test` runs the automated Flutter tests.

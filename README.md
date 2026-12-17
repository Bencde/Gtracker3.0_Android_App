# GPStracker3

GPStracker3 is a Flutter application for connecting to a GPS tracker over MQTT.
It provides a map-based view for tracker and phone positions, tracker status,
recorded routes, GPS controls, and hardware diagnostics.

> **Project status:** This README describes the current implementation in this
> repository. A compatible MQTT broker and tracker firmware are required for
> tracker features to work.

## Features

- Connect to an MQTT broker over TLS and pair with a tracker.
- View tracker connection, cellular signal, GPS, and battery status.
- Request a single tracker position.
- Display the phone's current location on the map.
- Save downloaded routes locally and select routes to display on the map.
- Display multiple saved routes with distinct colors.
- Start or stop continuous tracker recording.
- Enable or disable tracker GPS and request tracker shutdown.
- Run sensor, flash-memory, and ADC diagnostics.
- Display tracker and phone positions on an OpenStreetMap-based map.

## Implementation status

| Feature | Implemented | In progress |
| --- | :---: | :---: |
| MQTT connection and tracker pairing | [x] | [ ] |
| Tracker status: connection, cellular signal, GPS, and battery | [x] | [ ] |
| Request a single tracker position | [x] | [ ] |
| Phone location and map display | [x] | [ ] |
| View recorded tracker routes | [x] | [ ] |
| Start or stop continuous recording | [x] | [ ] |
| Enable or disable tracker GPS; request shutdown | [x] | [ ] |
| Sensor, flash-memory, and ADC diagnostics | [x] | [ ] |
| Saving downloaded routes from the tracker | [ ] | [x] |



No in-progress features are currently documented.

## Requirements

- Flutter SDK with a Dart SDK satisfying the constraint in `pubspec.yaml`
  (`^3.13.7`).
- A supported device, emulator, or desktop target configured for Flutter.
- A compatible MQTT broker and tracker firmware for tracker operations.
- Location services and location permission enabled to use the phone-location
  feature.

Install Flutter and configure the platform toolchains by following the
[official Flutter installation guide](https://docs.flutter.dev/get-started/install).

## Getting started

From the repository root, install dependencies:

```shell
flutter pub get
```

List available devices:

```shell
flutter devices
```

Run the app on the default connected device:

```shell
flutter run
```

To select a device explicitly, use its ID from `flutter devices`:

```shell
flutter run -d <device-id>
```

## Using the app

1. Launch GPStracker3.
2. Open **Manage connection**.
3. Enter the tracker prefix configured for your tracker and connect.
4. Once paired, use the map toolbar to request status, run diagnostics, toggle
   GPS, or turn off the tracker.
5. Use **Single position** to request one tracker location.
6. Use **Continuous recording** to start or stop recording. The app saves the
   downloaded route under that recording.
7. Open **Saved routes** to show or hide routes, or delete one after confirming.
   Multiple selected routes are displayed together on the map.
8. Use **Show my location** to request permission and display the phone's
   current position.

Some tracker actions are disabled until a tracker is paired. The phone-location
feature uses the device's location permission independently of the tracker
connection.

## Configuration

The broker host, MQTT account credentials, tracker prefix, and tracker pairing
key can be configured in the ignored local file
`lib/config/app_settings.local.json`. A safe template is provided as
[`lib/config/app_settings.local.example.json`](lib/config/app_settings.local.example.json).

See the [development guide](docs/development.md) for setup and run instructions.
Do not commit credentials or pairing secrets to source control. Values embedded
in a Flutter client can be extracted from the built application; a mobile or
desktop app is not a secure place to store long-lived secrets. For production
deployments, use an appropriate provisioning or backend-mediated
authentication design.

The MQTT service uses a secure broker connection. Confirm that the broker
supports the configured TLS endpoint and credentials.

## Development

The main application code is under `lib/`:

```text
lib/
  main.dart                 Application entry point
  app.dart                  Root widget and theme
  config/                   Application configuration
  features/tracker/         Tracker screen and presentation widgets
  models/                   Tracker data models and states
  services/                 MQTT, location, and installation identity
```

Useful development commands:

```shell
dart format lib test
flutter analyze
flutter test
```

To run a particular test file:

```shell
flutter test test/tracker_status_test.dart
```

## Documentation

- [User Guide](docs/user-guide.md) — connect to a tracker and use the app
  features.
- [Architecture](docs/architecture.md) — components, responsibilities, and
  runtime data flows.
- [Development Guide](docs/development.md) — environment setup, validation,
  builds, and contribution checklist.
- [Codebase overview](docs/kodbazis-attekintes.md) — files, responsibilities,
  and the current application data flow.
- [Dart and Flutter learning guide](docs/dart-flutter-tanulasi-utmutato.md) —
  language and framework concepts used by this project.

To generate Dart API documentation from `///` comments, run:

```shell
dart doc
```

The generated site is written to `doc/api/`; open `doc/api/index.html` in a
browser to view it. This generated reference covers the documented public Dart
API. It does not replace the user and architecture guides above.

## Map data and attribution

The map uses OpenStreetMap data and displays OpenStreetMap attribution. The
default tile URL uses the public OpenStreetMap tile service. Before deploying
the app at scale, review the
[OpenStreetMap tile usage policy](https://operations.osmfoundation.org/policies/tiles)
and choose a tile provider appropriate for your usage.

## Troubleshooting

- **Flutter cannot find a device:** run `flutter devices` and verify that the
  target platform's development tools and emulator/device are configured.
- **Dependencies are missing:** run `flutter pub get` from the repository root.
- **Tracker connection or pairing fails:** verify the broker endpoint, TLS
  port, credentials, tracker prefix, pairing configuration, network access, and
  that the tracker is powered on and reachable.
- **Phone location is unavailable:** enable device location services and grant
  location permission to the app.
- **The map is blank or does not load tiles:** check network access and review
  the selected tile provider's availability and usage policy.

## License

No `LICENSE` file is currently included in this repository. Add a license
before redistributing the project, and verify that the licenses of its
dependencies and any map or other external services meet your distribution
requirements.

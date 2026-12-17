# GPStracker3 Development Guide

This guide covers setting up the project, running it locally, validating
changes, and producing platform builds.

## Prerequisites

- Flutter SDK installed and available on `PATH`.
- A Dart SDK satisfying the `environment.sdk` constraint in `pubspec.yaml`
  (`^3.13.7`).
- Platform toolchains for the targets you intend to run or build:
  - Android SDK and an Android device or emulator for Android.
  - Xcode and an iOS device or simulator for iOS. iOS builds require macOS.
  - The relevant desktop development tools for Windows, Linux, or macOS.
  - A supported browser for web development.
- A compatible MQTT broker and tracker firmware to test tracker operations.

See the [Flutter installation guide](https://docs.flutter.dev/get-started/install)
for platform-specific setup instructions.

## Get the source ready

From the repository root, install the package dependencies:

```shell
flutter pub get
```

Check the local Flutter and toolchain setup:

```shell
flutter doctor
flutter devices
```

## Run the application

Run on the default connected device:

```shell
flutter run
```

Choose a specific device by ID:

```shell
flutter run -d <device-id>
```

Running with plain `flutter run` does not load tracker credentials. For VS Code
debugging, select the **GPStracker3 (local tracker settings)** launch
configuration; it passes the local settings file to Flutter automatically.

The app can start without a tracker connection, but MQTT-dependent actions
require a reachable broker and a compatible paired tracker. Phone-location
testing also requires device location services and permission.

For local tracker testing, create a local copy of the ignored configuration
file:

```powershell
Copy-Item lib\config\app_settings.local.example.json lib\config\app_settings.local.json
```

Fill in the local file, then run:

```powershell
flutter run --dart-define-from-file=lib/config/app_settings.local.json
```

The VS Code launch configuration uses this same file. On an emulator, select
that configuration in the Run and Debug dropdown before starting the app.

The local JSON file is ignored by Git. Values supplied with
`--dart-define-from-file` are still compiled into the app and can be extracted
from the built binary; this keeps them out of source control but does not make
them secret. Use only restricted development credentials, not long-lived
production credentials.

## Performance and memory snapshot

The following is a single Flutter DevTools capture, not a benchmark:

- **Date:** 2026-12-10
- **Mode:** Profile
- **Device:** Android x64 emulator (`sdk gphone16k x86 64`)
- **Renderer:** Impeller
- **Memory:** Profile Memory showed 13.9 MB total size, including 13.8 MB
  Dart heap. This is a Dart heap snapshot, not the app's total process memory.
- **Performance:** 58 FPS average; the capture also shows some slow frames.

Results depend on the app state and device. Use `flutter run --profile` and
Flutter DevTools to collect a comparable capture.

## Configure a development deployment

MQTT broker credentials and the tracker pairing key are supplied through the
local JSON file above; no live credentials should be stored in the tracked
[`lib/config/app_settings.dart`](../lib/config/app_settings.dart).

Do not commit real credentials or pairing secrets. Flutter client constants are
compiled into the app and should be considered extractable. Use test credentials
with limited permissions for development; use an appropriate provisioning or
backend-mediated design for production.

The MQTT service uses TLS. Make sure that the broker host, port, certificates,
and authentication configuration agree with the deployment.

## Validate changes

Format Dart source and tests:

```shell
dart format lib test
```

Run static analysis:

```shell
flutter analyze
```

Run all automated tests:

```shell
flutter test
```

Run a specific test file:

```shell
flutter test test/tracker_status_test.dart
```

Current tests cover status-model calculations, saved-route serialization and
SQLite persistence, route-list interactions, multiple colored map polylines,
and core tracker-screen behavior. SQLite repository tests use
`sqflite_common_ffi` with a temporary database. When changing a user-visible
behavior or parsing rule, update or add a focused test for that behavior.

Route-specific tests can be run together with:

```shell
flutter test test/saved_route_test.dart test/saved_route_repository_test.dart test/saved_routes_sheet_test.dart test/tracker_map_view_test.dart
```

## Generate API documentation

Public Dart API documentation is generated from `///` comments:

```shell
dart doc
```

Open `doc/api/index.html` in a browser to view the generated reference. The
generated output is derived from source and normally should not be edited by
hand. See the [Dart API documentation guide](https://dart.dev/tools/dart-doc)
for additional options.

## Build

Build commands depend on the target and the local platform toolchain. Common
examples include:

```shell
flutter build apk
flutter build appbundle
flutter build web
flutter build windows
flutter build linux
flutter build macos
flutter build ios
```

Some builds are only available on their native operating system; in particular,
iOS builds require macOS and Xcode. Consult Flutter's platform documentation
before setting up CI or release signing.

## Project map

```text
lib/
  main.dart
  app.dart
  config/
  features/tracker/
    tracker_page.dart
    widgets/
  models/
  services/
test/
docs/
```

See the [Architecture](architecture.md) document for component responsibilities
and request flows, and the [User Guide](user-guide.md) for user-facing behavior.

## Contribution checklist

Before sharing a change:

1. Keep changes focused on the intended feature or fix.
2. Format Dart files.
3. Run `flutter analyze`.
4. Run relevant tests, preferably `flutter test` for a complete local check.
5. Update the user, architecture, or README documentation if behavior or setup
   changed.
6. Confirm no secrets, generated build outputs, or local environment files were
   added to the change.

## Troubleshooting

- **Flutter command not found:** add the Flutter SDK's `bin` directory to
  `PATH`, then open a new terminal.
- **Dependency resolution fails:** verify the installed Flutter/Dart version
  against `pubspec.yaml`, then retry `flutter pub get`.
- **No devices are listed:** run `flutter doctor` and configure the target
  platform's SDK, emulator, or device.
- **MQTT connection fails:** verify network access, broker TLS endpoint,
  credentials, and deployment settings.
- **Location lookup fails:** check device services, app permission, and
  platform-specific permission configuration.
- **Map tiles are unavailable:** check internet connectivity and the selected
  tile provider's availability and policy.

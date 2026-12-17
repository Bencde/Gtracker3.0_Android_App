# GPStracker3 User Guide

This guide explains how to use the current GPStracker3 application. Tracker
operations require a compatible, powered-on tracker and access to its MQTT
broker.

## Launch the app

Start GPStracker3 on a supported device or emulator. The app opens the tracker
screen with a map and a status area. Before a tracker is connected, tracker
actions are disabled. The phone-location action can be used independently.

## Connect to a tracker

1. Select **Manage connection** on the map screen.
2. Enter the tracker prefix assigned to your device. It must use the
   `gtracker/<identifier>` format, for example `gtracker/01`.
3. Select **Connect** and wait for the broker connection and tracker pairing.
4. The panel reports whether the app is disconnected, connected to the broker,
   or paired with the tracker.

The app's broker endpoint and pairing configuration are deployment settings;
the tracker prefix entered here identifies the tracker topic. If connection or
pairing fails, check the network, broker availability, tracker power, and
deployment configuration.

Select **Disconnect** to release the pairing and close the broker connection.
Closing the panel does not itself disconnect the tracker.

## Read tracker status

The status area displays:

- tracker availability;
- cellular signal strength, when supplied by the tracker;
- GPS state and estimated GPS signal quality, when measurements are available;
- battery percentage, when reported.

Select **Request status** in the map toolbar to request a fresh status response.
Unavailable measurements are displayed as unavailable rather than being
estimated from unrelated data.

## Request a single position

Select **Single position** to ask the tracker for its current position. The
button is available when paired and not recording. On success, the tracker
marker is updated and the map moves to that position.

## Record and view a route

1. Select **Continuous recording** to start recording on the tracker.
2. While recording is active, use **Load saved route** on the map toolbar to
   download and display the latest route.
3. Select the recording control again to stop. The app requests the route once
   more and saves the final version.

Repeated downloads update the same saved recording. If the final request fails,
the last successfully saved route remains available, and **Load saved route**
can be used again while connected. If no route is returned, the app displays a
message. Route data is supplied by the tracker; the app does not independently
record a phone GPS trail.

Open **Saved routes** in the map toolbar to choose which downloaded routes are
shown. Each route has its own visibility control and color, so multiple routes
can appear on the map together. Use the trash icon to delete a route; the app
asks for confirmation first. Saved routes and their visibility choices remain
on the device after the app closes.

## Use phone location

Select **Show my location** to request the phone's current position. The first
use may prompt for location permission. Enable the device's location services
and grant permission to use this feature. The app moves the map to the returned
phone location.

If permission has been permanently denied, enable it in the operating system's
app settings. If location services are off, turn them on and try again.

## Control tracker GPS and power

- Use the GPS action in the map toolbar to enable or disable GPS on the tracker.
  Enabling GPS may take time while the tracker acquires a fix.
- Use the power action to request tracker shutdown. The app asks for
  confirmation before sending the command.

These controls require an active tracker pairing. Turning off the tracker can
end the connection; reconnect only after the tracker is available again.

## Run diagnostics

The map toolbar provides three hardware diagnostics:

- **Sensor test**
- **Flash test**
- **ADC test**

Only one diagnostic runs at a time. When it finishes, the app displays the
returned values in a result dialog. A failure is shown as a message. Diagnostic
results depend on the response provided by the tracker's firmware.

## Map and attribution

The map shows the tracker marker, phone marker, and recorded route when those
values are available. It can be panned and zoomed. OpenStreetMap attribution is
displayed in the app.

The default map layer uses the public OpenStreetMap tile service. Its capacity
and usage policy may not be suitable for every production deployment. See the
[OpenStreetMap tile usage policy](https://operations.osmfoundation.org/policies/tiles).

## Common issues

| Issue | What to check |
| --- | --- |
| Connect button is disabled | Check that a connection attempt is not already running and that the broker is not already connected. |
| Pairing does not complete | Verify the tracker prefix, pairing configuration, broker access, tracker power, and network connectivity. |
| Tracker controls are disabled | Confirm that the tracker is paired, not only that the broker is connected. |
| Single position is unavailable | Check that recording is stopped and that the tracker has a usable GPS state. |
| Phone location is unavailable | Enable location services and grant the app location permission. |
| Map tiles do not appear | Check internet access and the tile service's availability and usage policy. |
| Route is empty | Confirm that the tracker has recorded route data and that the firmware supports route retrieval. |

For installation and developer commands, see the [Development Guide](development.md).

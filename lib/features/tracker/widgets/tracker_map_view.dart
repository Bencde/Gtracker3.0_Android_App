import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Renders the map, tracker and phone markers, and the recorded route.
class TrackerMapView extends StatelessWidget {
  /// Creates a map view from the current positions and route data.
  const TrackerMapView({
    super.key,
    this.mapController,
    this.trackerPosition,
    this.phonePosition,
    this.recordedRoute = const [],
  });

  /// Map state and controller provided by the parent screen.
  final MapController? mapController;
  final LatLng? trackerPosition;
  final LatLng? phonePosition;
  final List<LatLng> recordedRoute;

  /// Builds the OpenStreetMap layers and any available location markers.
  @override
  Widget build(BuildContext context) {
    final position = trackerPosition;
    final colors = Theme.of(context).colorScheme;

    return Semantics(
      label: 'Interactive OpenStreetMap map',
      child: FlutterMap(
        options: MapOptions(
          initialCenter: position ?? const LatLng(47.4979, 19.0404),
          initialZoom: 13,
          minZoom: 3,
          maxZoom: 19,
        ),
        mapController: mapController,
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.gtracker3',
            maxNativeZoom: 19,
          ),
          if (recordedRoute.length > 1)
            PolylineLayer(
              polylines: [
                Polyline(
                  points: recordedRoute,
                  strokeWidth: 4,
                  color: colors.primary,
                ),
              ],
            ),
          if (position != null || phonePosition != null)
            MarkerLayer(
              markers: [
                if (position != null)
                  Marker(
                    point: position,
                    width: 40,
                    height: 40,
                    child: Icon(
                      Icons.location_pin,
                      color: colors.primary,
                      size: 40,
                    ),
                  ),
                if (phonePosition != null)
                  Marker(
                    point: phonePosition!,
                    width: 40,
                    height: 40,
                    child: Icon(
                      Icons.my_location_rounded,
                      color: colors.tertiary,
                      size: 32,
                    ),
                  ),
              ],
            ),
          RichAttributionWidget(
            attributions: [TextSourceAttribution('OpenStreetMap contributors')],
          ),
        ],
      ),
    );
  }
}

/// Shows a compact textual attribution for the map source.
class MapAttribution extends StatelessWidget {
  /// Creates the map attribution label.
  const MapAttribution({super.key});

  /// Builds the attribution text using the current theme.
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Text(
        'Map: OpenStreetMap',
        style: Theme.of(context).textTheme.labelSmall,
      ),
    );
  }
}

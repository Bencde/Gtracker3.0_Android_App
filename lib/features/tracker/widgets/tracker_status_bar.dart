import 'package:material_ui/material_ui.dart';

/// Summarizes tracker connectivity, signal, GPS, and battery state.
class TrackerStatusBar extends StatelessWidget {
  /// Creates the status bar from the latest tracker measurements.
  const TrackerStatusBar({
    super.key,
    required this.isConnected,
    required this.signalStrengthDbm,
    required this.isGpsEnabled,
    required this.gpsFix,
    required this.gpsStrengthPercent,
    required this.batteryPercent,
  });

  /// Values used to derive and display the status cells.
  final bool isConnected;
  final int? signalStrengthDbm;
  final bool? isGpsEnabled;
  final bool? gpsFix;
  final int? gpsStrengthPercent;
  final int? batteryPercent;

  /// Builds a responsive row or grid of tracker status values.
  @override
  Widget build(BuildContext context) {
    var gpsText = '—';
    if (isGpsEnabled == false) {
      gpsText = 'Off';
    } else if (isGpsEnabled == true) {
      final strength = gpsStrengthPercent;
      if (strength == null) {
        gpsText = gpsFix == false ? 'On · No fix' : 'On · No data';
      } else {
        gpsText = gpsFix == false
            ? 'On · $strength% · No fix'
            : 'On · $strength%';
      }
    }

    final cells = [
      StatusCell(
        icon: isConnected ? Icons.link_rounded : Icons.link_off_rounded,
        label: 'Device',
        value: isConnected ? 'Available' : 'Not connected',
      ),
      StatusCell(
        icon: Icons.signal_cellular_alt_rounded,
        label: 'Signal strength',
        value: signalStrengthDbm == null ? '—' : '$signalStrengthDbm dBm',
      ),
      StatusCell(
        icon: switch (isGpsEnabled) {
          true => Icons.gps_fixed_rounded,
          false => Icons.gps_off_rounded,
          null => Icons.gps_not_fixed_rounded,
        },
        label: 'GPS',
        value: gpsText,
      ),
      StatusCell(
        icon: batteryPercent == null
            ? Icons.battery_unknown_rounded
            : Icons.battery_std_rounded,
        label: 'Battery',
        value: batteryPercent == null ? '—' : '$batteryPercent%',
      ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
          final columns = constraints.maxWidth >= 600 && !largeText ? 4 : 2;
          final cellWidth =
              (constraints.maxWidth - (columns - 1) * 8) / columns;

          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final cell in cells) SizedBox(width: cellWidth, child: cell),
            ],
          );
        },
      ),
    );
  }
}

/// Displays one icon, label, and value in the tracker status bar.
class StatusCell extends StatelessWidget {
  /// Creates a status cell with its icon and text.
  const StatusCell({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  /// Content rendered by this status cell.
  final IconData icon;
  final String label;
  final String value;

  /// Builds the cell using the active application theme.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.labelSmall),
                const SizedBox(height: 2),
                Text(value, style: theme.textTheme.labelLarge),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

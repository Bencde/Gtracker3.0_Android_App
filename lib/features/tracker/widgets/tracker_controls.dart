import 'package:material_ui/material_ui.dart';

/// Displays the tracker's position and continuous-recording controls.
class TrackerControls extends StatelessWidget {
  /// Creates the controls using the current state and action callbacks.
  const TrackerControls({
    super.key,
    required this.isConnected,
    required this.isRecording,
    required this.isRecordingTogglePending,
    required this.isRouteRequestPending,
    required this.isPositionRequestPending,
    required this.onPosition,
    required this.onRecording,
  });

  /// State and callbacks provided by the tracker page.
  final bool isConnected;
  final bool isRecording;
  final bool isRecordingTogglePending;
  final bool isRouteRequestPending;
  final bool isPositionRequestPending;
  final VoidCallback onPosition;
  final VoidCallback onRecording;

  /// Builds responsive controls and disables actions that cannot currently run.
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final positionButton = FilledButton.tonalIcon(
      onPressed: !isConnected || isRecording || isPositionRequestPending
          ? null
          : onPosition,
      icon: isPositionRequestPending
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.my_location_rounded),
      label: const Text('Single position', textAlign: TextAlign.center),
    );
    final recordingButton = FilledButton.icon(
      onPressed:
          isConnected && !isRecordingTogglePending && !isRouteRequestPending
          ? onRecording
          : null,
      style: isRecording
          ? FilledButton.styleFrom(
              backgroundColor: colors.error,
              foregroundColor: colors.onError,
            )
          : null,
      icon: isRecordingTogglePending
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(
              isRecording
                  ? Icons.stop_rounded
                  : Icons.radio_button_checked_rounded,
            ),
      label: Text(
        isRecordingTogglePending
            ? isRecording
                  ? 'Stopping...'
                  : 'Starting...'
            : isRecording
            ? 'Stop recording'
            : 'Continuous recording',
        textAlign: TextAlign.center,
      ),
    );

    return Material(
      color: colors.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final largeText = MediaQuery.textScalerOf(context).scale(14) > 18;

              if (constraints.maxWidth < 340 || largeText) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    positionButton,
                    const SizedBox(height: 8),
                    recordingButton,
                  ],
                );
              }

              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: positionButton),
                    const SizedBox(width: 8),
                    Expanded(child: recordingButton),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

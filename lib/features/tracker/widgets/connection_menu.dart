import 'package:material_ui/material_ui.dart';

/// Displays connection state and actions in the tracker connection sheet.
class ConnectionMenu extends StatelessWidget {
  /// Creates the menu with current connection state and callbacks.
  const ConnectionMenu({
    super.key,
    required this.isBrokerConnected,
    required this.isTrackerConnected,
    required this.isConnecting,
    required this.connectionError,
    required this.trackerPrefixController,
    required this.onConnect,
    required this.onDisconnect,
    required this.scrollController,
  });

  /// Connection state and UI dependencies supplied by the owning page.
  final bool isBrokerConnected;
  final bool isTrackerConnected;
  final bool isConnecting;
  final String? connectionError;
  final TextEditingController trackerPrefixController;
  final Future<void> Function(String trackerPrefix) onConnect;
  final Future<void> Function() onDisconnect;
  final ScrollController scrollController;

  /// Builds the connection form and its connect, disconnect, and close actions.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        controller: scrollController,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 32,
                height: 4,
                margin: const EdgeInsets.only(bottom: 24),
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurfaceVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text('Connection', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              isTrackerConnected
                  ? 'Tracker is paired'
                  : isBrokerConnected
                  ? 'Broker connected; tracker not paired'
                  : isConnecting
                  ? 'Connecting or waiting for tracker reply...'
                  : 'Not connected',
              style: theme.textTheme.bodyMedium,
            ),
            if (connectionError != null) ...[
              const SizedBox(height: 8),
              Text(
                connectionError!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: trackerPrefixController,
              keyboardType: TextInputType.text,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Tracker prefix',
                hintText: 'gtracker/01',
                prefixIcon: Icon(Icons.tag_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: isConnecting || isBrokerConnected
                  ? null
                  : () async => onConnect(trackerPrefixController.text.trim()),
              icon: const Icon(Icons.link_rounded),
              label: Text(
                isConnecting ? 'Connecting...' : 'Connect',
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: isBrokerConnected ? onDisconnect : null,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 56),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
              ),
              icon: const Icon(Icons.link_off_rounded),
              label: const Text('Disconnect', textAlign: TextAlign.center),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }
}

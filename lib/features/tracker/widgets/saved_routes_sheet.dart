import 'package:material_ui/material_ui.dart';
import 'package:gtracker3/models/saved_route.dart';

/// Displays saved routes with independent map visibility and delete actions.
class SavedRoutesSheet extends StatelessWidget {
  /// Creates the route list sheet from persisted routes and callbacks.
  const SavedRoutesSheet({
    super.key,
    required this.routes,
    required this.isLoading,
    required this.errorMessage,
    required this.onRetry,
    required this.onVisibilityChanged,
    required this.onDelete,
    required this.onClose,
  });

  /// Saved routes to display, ordered newest first by the repository.
  final List<SavedRoute> routes;

  /// Whether the local route list is still loading.
  final bool isLoading;

  /// A user-facing storage error, if loading failed.
  final String? errorMessage;

  /// Retries loading the local route list.
  final VoidCallback onRetry;

  /// Updates whether [route] is visible on the map.
  final Future<void> Function(SavedRoute route, bool isVisible)
  onVisibilityChanged;

  /// Deletes [route] after confirmation.
  final Future<void> Function(SavedRoute route) onDelete;

  /// Closes the modal sheet.
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Saved routes',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    onPressed: onClose,
                    tooltip: 'Close saved routes',
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(child: _buildContents(context, colors)),
          ],
        ),
      ),
    );
  }

  Widget _buildContents(BuildContext context, ColorScheme colors) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final error = errorMessage;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed: onRetry,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (routes.isEmpty) {
      return const Center(child: Text('No downloaded routes yet.'));
    }

    return ListView.separated(
      itemCount: routes.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final route = routes[index];
        return ListTile(
          leading: Checkbox(
            value: route.isVisible,
            shape: const CircleBorder(),
            activeColor: Color(route.colorValue),
            onChanged: (value) {
              if (value != null) {
                onVisibilityChanged(route, value);
              }
            },
          ),
          title: Text(route.name),
          subtitle: Text(
            '${route.trackerPrefix} · ${_formatDateTime(route.updatedAt)}',
          ),
          trailing: IconButton(
            tooltip: 'Delete ${route.name}',
            onPressed: () => _confirmDelete(context, route),
            icon: Icon(Icons.delete_outline_rounded, color: colors.error),
          ),
          onTap: () => onVisibilityChanged(route, !route.isVisible),
        );
      },
    );
  }

  Future<void> _confirmDelete(BuildContext context, SavedRoute route) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete route?'),
        content: Text('Are you sure you want to delete "${route.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) await onDelete(route);
  }

  String _formatDateTime(DateTime value) {
    final local = value.toLocal();
    String twoDigits(int component) => component.toString().padLeft(2, '0');

    return '${local.year}-${twoDigits(local.month)}-${twoDigits(local.day)} '
        '${twoDigits(local.hour)}:${twoDigits(local.minute)}';
  }
}

import 'package:material_ui/material_ui.dart';

/// Provides a scrollable, themed vertical container for tracker actions.
class ToolRail extends StatelessWidget {
  /// Creates a rail containing the given action widgets.
  const ToolRail({super.key, required this.actions});

  /// Buttons and other controls displayed in the rail.
  final List<Widget> actions;

  /// Builds the rail and applies shared icon-button styling.
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      elevation: 2,
      shadowColor: const Color(0x26000000),
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: IconButtonTheme(
          data: IconButtonThemeData(
            style: IconButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: actions),
        ),
      ),
    );
  }
}

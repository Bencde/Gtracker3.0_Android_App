import 'package:material_ui/material_ui.dart';
import 'package:gtracker3/features/tracker/tracker_page.dart';

/// Configures the application theme and opens the tracker screen.
class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.installationId});

  final String installationId;

  /// Builds the root Material application and applies the shared theme.
  @override
  Widget build(BuildContext context) {
    final colors =
        ColorScheme.fromSeed(
          seedColor: const Color.fromARGB(255, 0, 36, 32),
          brightness: Brightness.light,
        ).copyWith(
          surface: const Color.fromARGB(255, 65, 165, 145),
          surfaceContainerLow: const Color.fromARGB(255, 196, 195, 195),
        );

    return MaterialApp(
      title: 'GPStracker3.0',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colors,
        scaffoldBackgroundColor: colors.surface,
        appBarTheme: AppBarTheme(
          backgroundColor: colors.surface,
          foregroundColor: colors.onSurface,
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
          elevation: 0,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 56),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ),
      ),
      home: TrackerPage(installationId: installationId),
    );
  }
}

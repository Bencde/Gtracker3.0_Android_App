import 'package:material_ui/material_ui.dart';
import 'package:gtracker3/app.dart';
import 'package:gtracker3/services/app_identity.dart';

export 'app.dart';

/// Initializes Flutter and launches the tracker application.
Future<void> main() async {
  // Load the persistent installation identifier before creating the widget tree.
  WidgetsFlutterBinding.ensureInitialized();
  final installationId = await loadInstallationId();

  runApp(MyApp(installationId: installationId));
}

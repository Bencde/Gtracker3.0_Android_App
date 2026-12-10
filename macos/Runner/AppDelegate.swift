import Cocoa
import FlutterMacOS

/// Defines application-level behavior for the macOS Flutter runner.
@main
class AppDelegate: FlutterAppDelegate {
  /// Terminates the application when its last window is closed.
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  /// Allows the system to restore the app's secure window state.
  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}

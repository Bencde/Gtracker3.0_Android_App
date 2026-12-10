import Cocoa
import FlutterMacOS

/// Hosts the Flutter view inside the application's main macOS window.
class MainFlutterWindow: NSWindow {
  /// Creates the Flutter controller and registers plugins after nib loading.
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}

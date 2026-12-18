import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    let available = self.screen?.visibleFrame.size ?? NSSize(width: 1200, height: 900)
    self.setContentSize(NSSize(
      width: min(1100, available.width - 64),
      height: min(760, available.height - 96)
    ))
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}

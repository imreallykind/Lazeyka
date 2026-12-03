import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    let channel = FlutterMethodChannel(
      name: "lazeyka/win",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    if let appDelegate = NSApp.delegate as? AppDelegate {
      self.delegate = appDelegate
      appDelegate.attach(window: self, channel: channel)
    }

    if CommandLine.arguments.contains("--autostart") {
      DispatchQueue.main.async {
        self.orderOut(nil)
      }
    }

    super.awakeFromNib()
  }
}

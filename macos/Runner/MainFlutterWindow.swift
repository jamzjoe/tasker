import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow, NSWindowDelegate {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.title = "Tasker"
    self.delegate = self
    self.minSize = NSSize(width: 340, height: 420)

    RegisterGeneratedPlugins(registry: flutterViewController)
    IdleDetectorPlugin.register(with: flutterViewController.registrar(forPlugin: "IdleDetectorPlugin"))

    super.awakeFromNib()
  }

  func windowShouldClose(_ sender: NSWindow) -> Bool {
    sender.orderOut(nil)
    return false
  }
}

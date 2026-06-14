import Cocoa

class StatusBarController: NSObject {
  static let shared = StatusBarController()

  private var statusItem: NSStatusItem?
  private var menu: NSMenu?

  func setup() {
    guard statusItem == nil else {
      return
    }

    statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    statusItem?.button?.title = "⏱ --:--"
    statusItem?.button?.action = #selector(onClick)
    statusItem?.button?.target = self
    statusItem?.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])

    menu = NSMenu()
    menu?.addItem(withTitle: "Open Tasker", action: #selector(openApp), keyEquivalent: "")
    menu?.addItem(NSMenuItem.separator())
    menu?.addItem(withTitle: "Quit Tasker", action: #selector(quitApp), keyEquivalent: "q")

    for item in menu?.items ?? [] {
      item.target = self
    }
  }

  func setVisible(_ visible: Bool) {
    if visible {
      setup()
    } else if let item = statusItem {
      NSStatusBar.system.removeStatusItem(item)
      statusItem = nil
      menu = nil
    }
  }

  func updateTitle(_ title: String) {
    setup()
    statusItem?.button?.title = title
  }

  func updateToolTip(_ toolTip: String) {
    setup()
    statusItem?.button?.toolTip = toolTip
  }

  @objc private func onClick() {
    let event = NSApp.currentEvent
    if event?.type == .rightMouseUp {
      guard let button = statusItem?.button, let menu else {
        return
      }
      menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 4), in: button)
      return
    }
    openApp()
  }

  @objc func openApp() {
    NSApp.activate(ignoringOtherApps: true)
    for window in NSApp.windows where window.canBecomeKey {
      window.makeKeyAndOrderFront(nil)
    }
  }

  @objc func quitApp() {
    NSApp.terminate(nil)
  }
}

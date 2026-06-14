import Cocoa
import CoreGraphics
import FlutterMacOS
import UserNotifications

class IdleDetectorPlugin: NSObject, FlutterPlugin {
  private var alarmTimer: Timer?
  private var alarmSound: NSSound?
  private var customAlarmPath: String?

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "com.tasker/idle",
      binaryMessenger: registrar.messenger
    )
    let instance = IdleDetectorPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getIdleSeconds":
      result(getIdleSeconds())
    case "requestNotificationPermission":
      requestNotificationPermission(result: result)
    case "showNotification":
      let args = call.arguments as? [String: Any]
      let title = args?["title"] as? String ?? "Tasker"
      let body = args?["body"] as? String ?? "You have been idle."
      showNotification(title: title, body: body)
      result(nil)
    case "startAlarm":
      startAlarm()
      result(nil)
    case "stopAlarm":
      stopAlarm()
      result(nil)
    case "setAlarmSoundPath":
      let args = call.arguments as? [String: Any]
      let path = args?["path"] as? String
      customAlarmPath = path?.isEmpty == true ? nil : path
      result(nil)
    case "previewAlarmSound":
      stopAlarm()
      playAlarmSound(loop: false, force: true)
      result(nil)
    case "activateApp":
      StatusBarController.shared.openApp()
      result(nil)
    case "setupStatusBar":
      StatusBarController.shared.setup()
      result(nil)
    case "setStatusBarVisible":
      let args = call.arguments as? [String: Any]
      let visible = args?["visible"] as? Bool ?? true
      StatusBarController.shared.setVisible(visible)
      result(nil)
    case "updateStatusBarTitle":
      let args = call.arguments as? [String: Any]
      let title = args?["title"] as? String ?? "⏱ --:--"
      StatusBarController.shared.updateTitle(title)
      result(nil)
    case "updateStatusBarToolTip":
      let args = call.arguments as? [String: Any]
      let toolTip = args?["toolTip"] as? String ?? "Tasker"
      StatusBarController.shared.updateToolTip(toolTip)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func getIdleSeconds() -> Double {
    let anyInputEventType = CGEventType(rawValue: ~0)!
    return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInputEventType)
  }

  private func requestNotificationPermission(result: @escaping FlutterResult) {
    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
      DispatchQueue.main.async {
        result(granted)
      }
    }
  }

  private func showNotification(title: String, body: String) {
    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.sound = .default

    let request = UNNotificationRequest(
      identifier: UUID().uuidString,
      content: content,
      trigger: nil
    )

    UNUserNotificationCenter.current().add(request)
  }

  private func startAlarm() {
    stopAlarm()
    playAlarmSound(loop: true, force: true)
    if !hasCustomAlarmSound() {
      alarmTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
        self?.playAlarmSound(loop: false, force: true)
      }
    }
  }

  private func hasCustomAlarmSound() -> Bool {
    guard let path = customAlarmPath, !path.isEmpty else {
      return false
    }
    return FileManager.default.fileExists(atPath: path)
  }

  private func playAlarmSound(loop: Bool, force: Bool) {
    if !force && alarmSound?.isPlaying == true {
      return
    }

    alarmSound?.stop()
    alarmSound = nil

    if hasCustomAlarmSound(), let path = customAlarmPath {
      alarmSound = NSSound(contentsOfFile: path, byReference: false)
      alarmSound?.loops = loop
    } else {
      alarmSound = NSSound(named: "Sosumi")
      alarmSound?.loops = false
    }

    alarmSound?.volume = 1.0
    alarmSound?.play()
  }

  private func stopAlarm() {
    alarmTimer?.invalidate()
    alarmTimer = nil
    alarmSound?.stop()
    alarmSound = nil
  }
}

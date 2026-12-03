import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate, NSWindowDelegate {
  private weak var mainWindow: NSWindow?
  private var channel: FlutterMethodChannel?
  private var statusItem: NSStatusItem?
  private var currentIconName: String = ""
  private var menuIds: [String] = []
  private var pendingDeeplink: String?
  private var trayAdded = false
  private var quitting = false
  private var waitingTerminateReply = false

  func attach(window: NSWindow, channel: FlutterMethodChannel) {
    self.mainWindow = window
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handleMethod(call, result: result)
    }
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  override func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    if !flag {
      showWindow()
    }
    return true
  }

  override func application(_ application: NSApplication, open urls: [URL]) {
    guard let url = urls.first(where: { $0.scheme == "lazeyka" }) else { return }
    let text = url.absoluteString
    if let channel = channel {
      showWindow()
      channel.invokeMethod("deeplink", arguments: text)
    } else {
      pendingDeeplink = text
    }
  }

  func windowShouldClose(_ sender: NSWindow) -> Bool {
    if trayAdded && !quitting {
      sender.orderOut(nil)
      return false
    }
    return true
  }

  override func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    if quitting {
      stopDaemonBestEffort()
      return .terminateNow
    }
    guard let channel = channel else {
      stopDaemonBestEffort()
      return .terminateNow
    }
    quitting = true
    waitingTerminateReply = true
    channel.invokeMethod("trayMenu", arguments: "quit")
    // Safety fallback in case Dart does not answer within 2 seconds.
    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
      guard let self = self, self.waitingTerminateReply else { return }
      self.waitingTerminateReply = false
      self.stopDaemonBestEffort()
      NSApp.reply(toApplicationShouldTerminate: true)
    }
    return .terminateLater
  }

  private func handleMethod(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "tray":
      if let args = call.arguments as? [String: Any] {
        updateTray(args)
      }
      result(nil)
    case "show":
      showWindow()
      result(nil)
    case "hide":
      mainWindow?.orderOut(nil)
      result(nil)
    case "takeDeeplink":
      let link = pendingDeeplink
      pendingDeeplink = nil
      result(link)
    case "quit":
      quitting = true
      if waitingTerminateReply {
        waitingTerminateReply = false
        stopDaemonBestEffort()
        NSApp.reply(toApplicationShouldTerminate: true)
      } else {
        stopDaemonBestEffort()
        NSApp.terminate(nil)
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func showWindow() {
    guard let window = mainWindow else { return }
    if window.isMiniaturized {
      window.deminiaturize(nil)
    }
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }

  private func updateTray(_ args: [String: Any]) {
    if statusItem == nil {
      statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
      trayAdded = true
    }
    guard let item = statusItem else { return }

    let iconName = (args["icon"] as? String) ?? "off"
    if iconName != currentIconName {
      item.button?.image = renderMenuBarIcon(state: iconName)
      currentIconName = iconName
    }
    item.button?.toolTip = args["tooltip"] as? String

    let menu = NSMenu()
    menu.autoenablesItems = false
    menuIds.removeAll()

    if let rawItems = args["items"] as? [[String: Any]] {
      for raw in rawItems {
        let isSep = (raw["separator"] as? Bool) ?? false
        if isSep {
          menu.addItem(NSMenuItem.separator())
          continue
        }
        let id = (raw["id"] as? String) ?? ""
        let label = (raw["label"] as? String) ?? ""
        let enabled = (raw["enabled"] as? Bool) ?? true
        let menuItem = NSMenuItem(
          title: label,
          action: enabled ? #selector(onMenuItem(_:)) : nil,
          keyEquivalent: ""
        )
        menuItem.target = self
        menuItem.isEnabled = enabled
        menuItem.tag = menuIds.count
        menuIds.append(id)
        menu.addItem(menuItem)
      }
    }
    item.menu = menu
  }

  @objc private func onMenuItem(_ sender: NSMenuItem) {
    let idx = sender.tag
    guard idx >= 0 && idx < menuIds.count else { return }
    channel?.invokeMethod("trayMenu", arguments: menuIds[idx])
  }

  /// Draws the Lazeyka "arch-Л" mark at 18×18 pt for the macOS menu bar.
  private func renderMenuBarIcon(state: String) -> NSImage {
    let size = NSSize(width: 18, height: 18)
    let isOff = (state == "off")
    let image = NSImage(size: size, flipped: true) { _ in
      let scale: CGFloat = 18.0 / 120.0
      NSGraphicsContext.current?.cgContext.scaleBy(x: scale, y: scale)

      if isOff {
        // Template silhouette: macOS automatically tints black/white for light/dark menu bars.
        let arch = NSBezierPath()
        arch.move(to: NSPoint(x: 30, y: 100))
        arch.line(to: NSPoint(x: 30, y: 52))
        arch.curve(to: NSPoint(x: 60, y: 22), controlPoint1: NSPoint(x: 30, y: 22), controlPoint2: NSPoint(x: 60, y: 22))
        arch.curve(to: NSPoint(x: 90, y: 52), controlPoint1: NSPoint(x: 60, y: 22), controlPoint2: NSPoint(x: 90, y: 22))
        arch.line(to: NSPoint(x: 90, y: 100))
        arch.lineWidth = 16
        arch.lineCapStyle = .round
        NSColor.black.setStroke()
        arch.stroke()
      } else {
        let indigo = NSColor(srgbRed: 0x1E / 255.0, green: 0x1B / 255.0, blue: 0x4B / 255.0, alpha: 1.0)
        let cream = NSColor(srgbRed: 0xF5 / 255.0, green: 0xF0 / 255.0, blue: 0xE6 / 255.0, alpha: 1.0)
        let light = state == "on"
          ? NSColor(srgbRed: 0xF5 / 255.0, green: 0xB9 / 255.0, blue: 0x42 / 255.0, alpha: 1.0)
          : NSColor(srgbRed: 0x8A / 255.0, green: 0x6A / 255.0, blue: 0x2E / 255.0, alpha: 1.0)

        let bg = NSBezierPath(roundedRect: NSRect(x: 4, y: 4, width: 112, height: 112), xRadius: 26, yRadius: 26)
        indigo.setFill()
        bg.fill()

        let inner = NSBezierPath()
        inner.move(to: NSPoint(x: 42, y: 98))
        inner.line(to: NSPoint(x: 42, y: 56))
        inner.curve(to: NSPoint(x: 60, y: 36), controlPoint1: NSPoint(x: 42, y: 36), controlPoint2: NSPoint(x: 60, y: 36))
        inner.curve(to: NSPoint(x: 78, y: 56), controlPoint1: NSPoint(x: 60, y: 36), controlPoint2: NSPoint(x: 78, y: 36))
        inner.line(to: NSPoint(x: 78, y: 98))
        inner.close()
        light.setFill()
        inner.fill()

        let arch = NSBezierPath()
        arch.move(to: NSPoint(x: 34, y: 98))
        arch.line(to: NSPoint(x: 34, y: 52))
        arch.curve(to: NSPoint(x: 60, y: 26), controlPoint1: NSPoint(x: 34, y: 26), controlPoint2: NSPoint(x: 60, y: 26))
        arch.curve(to: NSPoint(x: 86, y: 52), controlPoint1: NSPoint(x: 60, y: 26), controlPoint2: NSPoint(x: 86, y: 26))
        arch.line(to: NSPoint(x: 86, y: 98))
        arch.lineWidth = 15
        arch.lineCapStyle = .round
        cream.setStroke()
        arch.stroke()
      }
      return true
    }
    image.isTemplate = isOff
    return image
  }

  /// Ensures `lazeyka-core` is never orphaned if the app exits abruptly (e.g. Cmd+Q).
  private func stopDaemonBestEffort() {
    let home = FileManager.default.homeDirectoryForCurrentUser.path
    let tokenPath = "\(home)/Library/Application Support/Lazeyka/token"
    guard let token = try? String(contentsOfFile: tokenPath, encoding: .utf8)
      .trimmingCharacters(in: .whitespacesAndNewlines),
      !token.isEmpty,
      let url = URL(string: "http://127.0.0.1:47392/shutdown")
    else { return }
    var req = URLRequest(url: url, timeoutInterval: 0.5)
    req.httpMethod = "POST"
    req.setValue(token, forHTTPHeaderField: "X-Lazeyka-Token")
    let sem = DispatchSemaphore(value: 0)
    URLSession.shared.dataTask(with: req) { _, _, _ in sem.signal() }.resume()
    _ = sem.wait(timeout: .now() + 0.5)
  }
}

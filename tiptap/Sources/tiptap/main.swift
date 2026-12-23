import AppKit
import TipTapCore

// Rest two fingers and tap a third to their left/right -> previous/next tab, four-finger click -> close tab.
// --debug prints what is recognized without sending keys or blocking clicks.
// --record FILE walks through a few gestures and saves the raw touches as CSV.
// --replay FILE runs a recording through the recognizer.

let debug = CommandLine.arguments.contains("--debug")

func log(_ message: String) {
  FileHandle.standardError.write(Data("tiptap: \(message)\n".utf8))
}

struct Shortcut {
  var name: String
  var key: CGKeyCode
  var flags: CGEventFlags

  static let previousTab = Shortcut(name: "ctrl+shift+tab", key: 48, flags: [.maskControl, .maskShift])
  static let nextTab = Shortcut(name: "ctrl+tab", key: 48, flags: .maskControl)
  static let closeTab = Shortcut(name: "cmd+w", key: 13, flags: .maskCommand)
}

/// Everything here runs on the main thread.
final class Gestures {
  private var trackpads: [Multitouch.Device: (state: TrackpadState, seen: TimeInterval)] = [:]
  private var swallowing = false
  private var lastSent: TimeInterval = 0
  private var warnedUnreadable = false
  private var tap: CFMachPort?
  private var monitor: Any?

  private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

  func reset() {
    trackpads = [:]
  }

  func frame(_ device: Multitouch.Device, _ touches: [Touch]?, _ timestamp: Double) {
    guard let touches else {
      trackpads[device] = nil
      if !warnedUnreadable { log("unreadable touch data, ignoring it") }
      warnedUnreadable = true
      return
    }
    var state = trackpads[device]?.state ?? TrackpadState()
    let outcome = state.update(touches, at: timestamp)
    trackpads[device] = (state, now)
    handle(outcome)
  }

  private func handle(_ outcome: TipTapRecognizer.Outcome?) {
    switch outcome {
    case let .fired(direction):
      if isTyping {
        if debug { log("ignored tiptap \(direction): typing") }
      } else {
        send(direction == .left ? .previousTab : .nextTab, for: "tiptap \(direction)")
      }
    case let .rejected(reason):
      if debug { log("rejected: \(reason)") }
    case nil:
      break
    }
  }

  /// A second guard next to palm detection. macOS reveals key presses only
  /// about 0.5 s late, so a shorter limit would never match. Our own key
  /// events don't count.
  private var isTyping: Bool {
    let sinceKey = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
    return sinceKey < 0.8 && abs((now - sinceKey) - lastSent) > 0.05
  }

  private func send(_ shortcut: Shortcut, for gesture: String) {
    if debug {
      log("\(gesture) -> \(shortcut.name)")
      return
    }
    let source = CGEventSource(stateID: .hidSystemState)
    for down in [true, false] {
      let event = CGEvent(keyboardEventSource: source, virtualKey: shortcut.key, keyDown: down)
      event?.flags = shortcut.flags
      event?.post(tap: .cgSessionEventTap)
    }
    lastSent = now
  }

  // MARK: Clicks

  /// Debug runs start from a terminal without Accessibility, where macOS leaves
  /// event taps disabled. Monitoring mouse events needs no permission.
  func monitorClicks() {
    monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .leftMouseUp, .rightMouseUp]) {
      [unowned self] event in
      switch event.type {
      case .leftMouseDown, .rightMouseDown:
        for pad in trackpads.values where now - pad.seen < 0.25 {
          log("click with \(pad.state.fingerCount) finger(s), \(pad.state.palmCount) palm(s)")
        }
        _ = shouldSwallow(.leftMouseDown)
      default:
        _ = shouldSwallow(.leftMouseUp)
      }
    }
  }

  func startClickTap() -> Bool {
    let types: [CGEventType] = [
      .leftMouseDown, .leftMouseUp, .leftMouseDragged, .rightMouseDown, .rightMouseUp, .rightMouseDragged,
    ]
    tap = CGEvent.tapCreate(
      tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
      eventsOfInterest: types.reduce(0) { $0 | (1 << $1.rawValue) },
      callback: { _, type, event, context in
        let gestures = Unmanaged<Gestures>.fromOpaque(context!).takeUnretainedValue()
        return gestures.shouldSwallow(type) ? nil : Unmanaged.passUnretained(event)
      },
      userInfo: Unmanaged.passUnretained(self).toOpaque())
    guard let tap else { return false }
    CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
    CGEvent.tapEnable(tap: tap, enable: true)
    return CGEvent.tapIsEnabled(tap: tap)
  }

  private func shouldSwallow(_ type: CGEventType) -> Bool {
    switch type {
    case .tapDisabledByTimeout, .tapDisabledByUserInput:
      swallowing = false
      if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
      return false
    case .leftMouseDown, .rightMouseDown:
      for device in Array(trackpads.keys) { handle(trackpads[device]?.state.buttonPressed()) }
      // Frames keep coming while fingers touch, so an old count is stale.
      swallowing = trackpads.values.contains { $0.state.fingerCount == 4 && now - $0.seen < 0.25 }
      if swallowing { send(.closeTab, for: "four-finger click") }
      return swallowing
    case .leftMouseUp, .rightMouseUp:
      defer { swallowing = false }
      return swallowing
    default:
      return swallowing
    }
  }
}

NSApplication.shared.setActivationPolicy(.accessory)

guard let multitouch = Multitouch() else {
  log("MultitouchSupport is unavailable on this macOS version")
  exit(0)  // A clean exit, so launchd doesn't keep retrying.
}
let gestures = Gestures()

func run() {
  if debug {
    gestures.monitorClicks()
  } else if !gestures.startClickTap() {
    log("could not watch clicks, is Accessibility allowed?")
    exit(1)
  }
  Multitouch.onFrame = gestures.frame
  Multitouch.onReset = gestures.reset
  multitouch.startDevices()
  multitouch.watchForDeviceChanges()
  NSWorkspace.shared.notificationCenter.addObserver(
    forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
  ) { _ in multitouch.scheduleRestart() }
}

if let index = CommandLine.arguments.firstIndex(of: "--replay"), CommandLine.arguments.count > index + 1 {
  replay(CommandLine.arguments[index + 1])
} else if let index = CommandLine.arguments.firstIndex(of: "--record"), CommandLine.arguments.count > index + 1 {
  record(to: CommandLine.arguments[index + 1], multitouch)
} else if debug {
  run()
} else {
  let prompt = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
  var running = AXIsProcessTrustedWithOptions(prompt)
  if running { run() } else { log("waiting for Accessibility permission") }
  Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
    let trusted = AXIsProcessTrusted()
    if trusted, !running {
      running = true
      run()
    } else if !trusted, running {
      // An active event tap without permission can block clicks. launchd restarts us.
      log("Accessibility permission was removed")
      exit(1)
    }
  }
}
NSApplication.shared.run()

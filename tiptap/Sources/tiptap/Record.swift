import CoreGraphics
import Foundation
import TipTapCore

/// Saves labeled raw touches for tuning. Key presses are not recorded, only
/// the time since the last one.
func record(to path: String, palm: Bool, _ multitouch: Multitouch) {
  let phases: [(label: String, prompt: String)] = palm ? [
    ("palm-left", "Palm resting, tip-tap LEFT. Lift and replace your hand now and then"),
    ("palm-right", "Palm resting, tip-tap RIGHT. Lift and replace your hand now and then"),
    ("palm-other", "Palm resting, NO tip-taps: move, scroll, click, swipe"),
  ] : [
    ("left", "Tip-tap LEFT, about once a second"),
    ("right", "Tip-tap RIGHT, about once a second"),
    ("scroll", "Scroll and move the pointer as usual"),
    ("typing", "Type anything, right here, as usual"),
  ]
  let pause = 3.0
  let length = 12.0
  var label: String?
  var rows = ["phase,time,sinceKey,contact,id,state,x,y," + (0..<24).map { "w\($0)" }.joined(separator: ",")]

  Multitouch.onRawFrame = { data, time in
    guard let label else { return }
    let sinceKey = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
    let prefix = "\(label),\(time),\(sinceKey)"
    if data.isEmpty { rows.append(prefix + ",-1,,,,," + String(repeating: ",", count: 23)) }
    data.withUnsafeBytes { buffer in
      for contact in 0..<(data.count / TouchRecord.stride) {
        let base = contact * TouchRecord.stride
        func int(_ offset: Int) -> Int32 { buffer.loadUnaligned(fromByteOffset: base + offset, as: Int32.self) }
        func float(_ offset: Int) -> Float { Float(bitPattern: UInt32(bitPattern: int(offset))) }
        let words = (0..<24).map { String(int($0 * 4)) }.joined(separator: ",")
        rows.append("\(prefix),\(contact),\(int(16)),\(int(20)),\(float(32)),\(float(36)),\(words)")
      }
    }
  }
  multitouch.startDevices()

  for (index, phase) in phases.enumerated() {
    let start = Double(index) * (pause + length)
    DispatchQueue.main.asyncAfter(deadline: .now() + start) {
      print("\n\(index + 1)/\(phases.count)  Get ready: \(phase.prompt)")
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + start + pause) {
      print("      GO (\(Int(length)) seconds)")
      label = phase.label
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + start + pause + length) {
      label = nil
      print("\n      Stop")
    }
  }
  DispatchQueue.main.asyncAfter(deadline: .now() + Double(phases.count) * (pause + length) + 0.5) {
    // Drop what was typed, so the shell doesn't run it.
    tcflush(STDIN_FILENO, TCIFLUSH)
    do {
      try rows.joined(separator: "\n").write(toFile: path, atomically: true, encoding: .utf8)
      print("\nSaved \(rows.count - 1) touches to \(path)")
      exit(0)
    } catch {
      log("could not save: \(error)")
      exit(1)
    }
  }
}

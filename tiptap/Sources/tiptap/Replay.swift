import Foundation
import TipTapCore

/// Runs a recording through the recognizer, with and without palm detection.
func replay(_ path: String) -> Never {
  guard let text = try? String(contentsOfFile: path, encoding: .utf8) else {
    log("can't read \(path)")
    exit(1)
  }
  var frames: [(phase: String, time: Double, bytes: [UInt8])] = []
  for line in text.split(separator: "\n").dropFirst() {
    let fields = line.split(separator: ",", omittingEmptySubsequences: false)
    guard fields.count >= 32, let time = Double(fields[1]), let contact = Int(fields[3]) else { continue }
    if contact <= 0 { frames.append((String(fields[0]), time, [])) }
    guard contact >= 0, !frames.isEmpty else { continue }
    for word in fields[8..<32] {
      withUnsafeBytes(of: Int32(word) ?? 0) { frames[frames.count - 1].bytes += $0 }
    }
  }

  var state = TrackpadState()
  var plain = TipTapRecognizer()
  var phase = ""
  var counts: [String: [String: Int]] = [:]
  for frame in frames {
    if frame.phase != phase {
      phase = frame.phase
      state = TrackpadState()
      plain = TipTapRecognizer()
    }
    let touches = frame.bytes.withUnsafeBytes {
      TouchRecord.read($0.baseAddress, count: frame.bytes.count / TouchRecord.stride)
    }
    guard let touches else {
      counts[phase, default: [:]]["unreadable", default: 0] += 1
      continue
    }
    if let outcome = plain.update(touches, at: frame.time) {
      counts[phase, default: [:]]["without palm detection: \(outcome)", default: 0] += 1
    }
    if let outcome = state.update(touches, at: frame.time) {
      counts[phase, default: [:]]["\(outcome)", default: 0] += 1
      print(String(format: "%@ %.2f %@", phase, frame.time - frames[0].time, "\(outcome)"))
    }
  }
  for (phase, results) in counts.sorted(by: { $0.key < $1.key }) {
    print("\n\(phase)")
    for (result, count) in results.sorted(by: { $0.key < $1.key }) { print("  \(count) x \(result)") }
  }
  exit(0)
}

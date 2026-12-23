/// A finger on the trackpad. Coordinates are normalized to 0...1, origin bottom left.
public struct Touch: Equatable {
  public var id: Int32
  public var x: Float
  public var y: Float
  /// Length of the contact patch.
  public var size: Float

  public init(id: Int32, x: Float, y: Float, size: Float = 8) {
    self.id = id
    self.x = x
    self.y = y
    self.size = size
  }

  func distance(to other: Touch) -> Float {
    let dx = x - other.x
    let dy = y - other.y
    return (dx * dx + dy * dy).squareRoot()
  }
}

/// Recognizes "rest two fingers, tap a third beside them" on a single trackpad.
/// BetterTouchTool calls this TipTap Left/Right (2 Fingers Fix).
/// Fires when the tapping finger lifts, and keeps going while the resting
/// fingers stay down, so repeated taps work.
public struct TipTapRecognizer {
  public enum Direction: String { case left, right }

  public enum Rejection: String {
    case restTooShort, tooSlow, moved, notBeside, extraFinger, clicked, palm, restingFingerLifted
  }

  public enum Outcome: Equatable, CustomStringConvertible {
    case fired(Direction)
    case rejected(Rejection)

    public var description: String {
      switch self {
      case let .fired(direction): "tiptap \(direction)"
      case let .rejected(reason): "rejected: \(reason)"
      }
    }
  }

  /// Both resting fingers must be down this long first. Recorded swipes land
  /// their fingers within about 0.01 s, the quickest tip-taps 0.04 s apart.
  public static let minRest = 0.03
  /// A longer third touch is a rest or a swipe.
  public static let maxTap = 0.25
  /// How far any finger may drift during the tap.
  public static let maxMovement: Float = 0.03
  /// How far outside the resting pair the tap must land.
  public static let minSideOffset: Float = 0.05

  private enum State {
    case waiting
    case resting(ids: Set<Int32>, since: Double)
    case tapping(fixed: [Touch], tap: Touch, start: Double, restingSince: Double)
    /// Not a tip-tap. Wait until at most two fingers are left.
    case blocked
  }

  private var state = State.waiting

  public init() {}

  /// Feed every frame, including the empty one after the last finger lifts.
  public mutating func update(_ touches: [Touch], at now: Double) -> Outcome? {
    switch touches.count {
    case 0, 1:
      let outcome = cancel(.restingFingerLifted)
      state = .waiting
      return outcome
    case 2:
      return updatePair(touches, at: now)
    case 3:
      return updateTriple(touches, at: now)
    default:
      let outcome = cancel(.extraFinger)
      state = .blocked
      return outcome
    }
  }

  /// Gives up on a tap in progress, for example because of a physical click.
  public mutating func cancel(_ reason: Rejection) -> Outcome? {
    if case .tapping = state { return reject(reason) }
    return nil
  }

  private mutating func updatePair(_ touches: [Touch], at now: Double) -> Outcome? {
    let ids = Set(touches.map(\.id))
    switch state {
    case .resting(ids, _):
      return nil
    case let .tapping(fixed, tap, start, restingSince):
      state = .resting(ids: ids, since: now)
      guard ids == Set(fixed.map(\.id)) else { return .rejected(.restingFingerLifted) }
      guard now - start <= Self.maxTap else { return .rejected(.tooSlow) }
      guard Self.still(fixed, in: touches) else { return .rejected(.moved) }
      state = .resting(ids: ids, since: restingSince)
      if tap.x <= fixed.map(\.x).min()! - Self.minSideOffset { return .fired(.left) }
      if tap.x >= fixed.map(\.x).max()! + Self.minSideOffset { return .fired(.right) }
      return .rejected(.notBeside)
    default:
      state = .resting(ids: ids, since: now)
      return nil
    }
  }

  private mutating func updateTriple(_ touches: [Touch], at now: Double) -> Outcome? {
    switch state {
    case let .resting(ids, since):
      let fixed = touches.filter { ids.contains($0.id) }
      guard fixed.count == 2, let tap = touches.first(where: { !ids.contains($0.id) }) else {
        state = .blocked
        return nil
      }
      guard now - since >= Self.minRest else { return reject(.restTooShort) }
      state = .tapping(fixed: fixed, tap: tap, start: now, restingSince: since)
      return nil
    case let .tapping(fixed, tap, start, _):
      guard Set(touches.map(\.id)) == Set(fixed.map(\.id) + [tap.id]) else { return reject(.extraFinger) }
      guard now - start <= Self.maxTap else { return reject(.tooSlow) }
      guard Self.still(fixed + [tap], in: touches) else { return reject(.moved) }
      return nil
    case .waiting, .blocked:
      state = .blocked
      return nil
    }
  }

  private static func still(_ before: [Touch], in touches: [Touch]) -> Bool {
    before.allSatisfy { old in
      touches.contains { $0.id == old.id && $0.distance(to: old) <= maxMovement }
    }
  }

  private mutating func reject(_ reason: Rejection) -> Outcome {
    state = .blocked
    return .rejected(reason)
  }
}

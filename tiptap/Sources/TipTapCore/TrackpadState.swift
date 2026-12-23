/// One trackpad: drops palms, then looks for tip-taps in what's left.
public struct TrackpadState {
  /// Contact length (major axis) from which a touch is a palm. Recorded
  /// fingertips stay below about 13, palms measure 15 to 26.
  public static let palmSize: Float = 14.5

  public private(set) var fingerCount = 0
  private var palms: Set<Int32> = []
  public var palmCount: Int { palms.count }
  private var recognizer = TipTapRecognizer()

  public init() {}

  public mutating func update(_ touches: [Touch], at now: Double) -> TipTapRecognizer.Outcome? {
    palms.formIntersection(touches.map(\.id))
    // Palms land small and grow, and shrink again while lifting, so once a
    // touch is a palm it stays one.
    let newPalms = touches.filter { $0.size >= Self.palmSize && !palms.contains($0.id) }.map(\.id)
    palms.formUnion(newPalms)
    // Removing a touch must not look like that finger lifting.
    let cancelled = newPalms.isEmpty ? nil : recognizer.cancel(.palm)
    let fingers = touches.filter { !palms.contains($0.id) }
    fingerCount = fingers.count
    return cancelled ?? recognizer.update(fingers, at: now)
  }

  public mutating func buttonPressed() -> TipTapRecognizer.Outcome? {
    recognizer.cancel(.clicked)
  }
}

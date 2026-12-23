/// Reads MultitouchSupport's private, undocumented touch records.
/// Anything outside the expected ranges means the layout changed, so the whole
/// frame is dropped instead of guessing.
public enum TouchRecord {
  public static let stride = 96
  static let idOffset = 16
  static let stateOffset = 20
  static let xOffset = 32
  static let yOffset = 36
  static let sizeOffset = 60

  /// Returns the fingers actually touching, or nil if the frame is unreadable.
  public static func read(_ base: UnsafeRawPointer?, count: Int) -> [Touch]? {
    guard count > 0 else { return count == 0 ? [] : nil }
    guard let base, count <= 32 else { return nil }
    var touches: [Touch] = []
    for index in 0..<count {
      let record = base + index * stride
      let id = record.loadUnaligned(fromByteOffset: idOffset, as: Int32.self)
      let state = record.loadUnaligned(fromByteOffset: stateOffset, as: Int32.self)
      let x = record.loadUnaligned(fromByteOffset: xOffset, as: Float.self)
      let y = record.loadUnaligned(fromByteOffset: yOffset, as: Float.self)
      let size = record.loadUnaligned(fromByteOffset: sizeOffset, as: Float.self)
      guard (0...7).contains(state), id >= 0,
            (-0.2...1.2).contains(x), (-0.2...1.2).contains(y), (0...200).contains(size)
      else { return nil }
      // 3 = making contact, 4 = touching. The rest are hovering or lifting.
      if state == 3 || state == 4 { touches.append(Touch(id: id, x: x, y: y, size: size)) }
    }
    guard Set(touches.map(\.id)).count == touches.count else { return nil }
    return touches
  }
}

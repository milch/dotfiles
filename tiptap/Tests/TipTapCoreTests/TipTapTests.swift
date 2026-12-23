import XCTest
@testable import TipTapCore

final class TipTapTests: XCTestCase {
  private var recognizer = TipTapRecognizer()
  private let rest = [Touch(id: 1, x: 0.45, y: 0.5), Touch(id: 2, x: 0.57, y: 0.6)]
  private let left = Touch(id: 3, x: 0.3, y: 0.45)
  private let right = Touch(id: 4, x: 0.7, y: 0.6)

  override func setUp() { recognizer = TipTapRecognizer() }

  private func feed(_ frames: [(Double, [Touch])]) -> [TipTapRecognizer.Outcome] {
    frames.compactMap { recognizer.update($0.1, at: $0.0) }
  }

  func testLeftAndRight() {
    XCTAssertEqual(feed([(0, rest), (0.3, rest + [left]), (0.4, rest)]), [.fired(.left)])
    XCTAssertEqual(feed([(0.6, [right] + rest), (0.7, rest)]), [.fired(.right)])
  }

  func testRapidRepeatsWhileResting() {
    XCTAssertEqual(
      feed([(0, rest), (0.2, rest + [right]), (0.25, rest), (0.3, rest + [right]), (0.35, rest)]),
      [.fired(.right), .fired(.right)])
  }

  func testOneRestingFingerIsNotEnough() {
    XCTAssertEqual(feed([(0, [rest[0]]), (0.3, [rest[0], right]), (0.4, [rest[0]])]), [])
  }

  func testFingersLandingTogetherAreNotATap() {
    XCTAssertEqual(feed([(0, rest + [left]), (0.1, rest)]), [])
    XCTAssertEqual(feed([(1, []), (2, rest), (2.03, rest + [left]), (2.1, rest)]), [.rejected(.restTooShort)])
  }

  func testSwipeIsRejected() {
    let swiped = (rest + [left]).map { Touch(id: $0.id, x: $0.x, y: $0.y + 0.1) }
    XCTAssertEqual(
      feed([(0, rest), (0.2, rest + [left]), (0.25, swiped), (0.3, Array(swiped.prefix(2)))]),
      [.rejected(.moved)])
  }

  func testLongTouchIsRejected() {
    XCTAssertEqual(feed([(0, rest), (0.2, rest + [left]), (0.6, rest)]), [.rejected(.tooSlow)])
  }

  func testFourthFingerBlocks() {
    XCTAssertEqual(
      feed([(0, rest), (0.2, rest + [left]), (0.22, rest + [left, right]), (0.25, rest + [left]), (0.3, rest)]),
      [.rejected(.extraFinger)])
  }

  func testClickIsRejected() {
    XCTAssertEqual(feed([(0, rest), (0.2, rest + [right])]), [])
    XCTAssertEqual(recognizer.cancel(.clicked), .rejected(.clicked))
    XCTAssertEqual(feed([(0.3, rest)]), [])
  }

  func testRestingFingerLiftingFirstIsRejected() {
    XCTAssertEqual(
      feed([(0, rest), (0.2, rest + [left]), (0.3, [rest[0], left])]), [.rejected(.restingFingerLifted)])
  }

  func testTapBetweenTheRestingFingersIsRejected() {
    let between = Touch(id: 3, x: 0.51, y: 0.8)
    XCTAssertEqual(feed([(0, rest), (0.2, rest + [between]), (0.3, rest)]), [.rejected(.notBeside)])
  }

  // MARK: Palms

  private func palm(_ id: Int32, _ x: Float, size: Float = 20) -> Touch { Touch(id: id, x: x, y: 0.4, size: size) }

  func testPalmsAreIgnored() {
    var pad = TrackpadState()
    XCTAssertNil(pad.update([palm(8, 0.05), palm(9, 0.92)], at: 0))
    XCTAssertNil(pad.update([palm(8, 0.05), palm(9, 0.92), left], at: 0.5))
    XCTAssertEqual(pad.fingerCount, 1)
    XCTAssertNil(pad.update([palm(8, 0.05), palm(9, 0.92)], at: 0.6))
  }

  func testTipTapWorksWithAPalmResting() {
    var pad = TrackpadState()
    XCTAssertNil(pad.update([palm(8, 0.05)] + rest, at: 0))
    XCTAssertNil(pad.update([palm(8, 0.05)] + rest + [right], at: 0.3))
    XCTAssertEqual(pad.update([palm(8, 0.05)] + rest, at: 0.4), .fired(.right))
  }

  func testTouchGrowingIntoAPalmIsNotATap() {
    var pad = TrackpadState()
    XCTAssertNil(pad.update(rest, at: 0))
    XCTAssertNil(pad.update(rest + [palm(9, 0.92, size: 9)], at: 0.3))
    XCTAssertEqual(pad.update(rest + [palm(9, 0.92)], at: 0.35), .rejected(.palm))
    XCTAssertNil(pad.update(rest + [palm(9, 0.92, size: 9)], at: 0.4))
    XCTAssertNil(pad.update(rest, at: 0.45))
  }

  // MARK: Touch records

  private func read(_ records: [(id: Int32, state: Int32, x: Float, y: Float)]) -> [Touch]? {
    var bytes = [UInt8](repeating: 0, count: records.count * TouchRecord.stride)
    return bytes.withUnsafeMutableBytes { buffer in
      for (index, record) in records.enumerated() {
        let base = index * TouchRecord.stride
        buffer.storeBytes(of: record.id, toByteOffset: base + 16, as: Int32.self)
        buffer.storeBytes(of: record.state, toByteOffset: base + 20, as: Int32.self)
        buffer.storeBytes(of: record.x, toByteOffset: base + 32, as: Float.self)
        buffer.storeBytes(of: record.y, toByteOffset: base + 36, as: Float.self)
        buffer.storeBytes(of: 8, toByteOffset: base + 60, as: Float.self)
      }
      return TouchRecord.read(buffer.baseAddress, count: records.count)
    }
  }

  func testReadsOnlyTouchingFingers() {
    XCTAssertEqual(read([(1, 4, 0.5, 0.5), (2, 7, 0.1, 0.1)]), [Touch(id: 1, x: 0.5, y: 0.5)])
    XCTAssertEqual(TouchRecord.read(nil, count: 0), [])
  }

  func testUnexpectedLayoutDropsTheFrame() {
    XCTAssertNil(read([(1, 99, 0.5, 0.5)]))
    XCTAssertNil(read([(1, 4, 40, 0.5)]))
    XCTAssertNil(read([(1, 4, .nan, 0.5)]))
    XCTAssertNil(read([(1, 4, 0.5, 0.5), (1, 4, 0.2, 0.5)]))
  }
}

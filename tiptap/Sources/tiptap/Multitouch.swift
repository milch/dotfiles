import Foundation
import IOKit
import TipTapCore

/// Streams touch frames from every trackpad through the private
/// MultitouchSupport framework. Frames are delivered on the main queue.
/// Only touched from the main thread, apart from the C callback, which hops there.
final class Multitouch: @unchecked Sendable {
  typealias Device = UnsafeMutableRawPointer
  private typealias Callback = @convention(c) (Device?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32
  private typealias CreateList = @convention(c) () -> Unmanaged<CFArray>?
  private typealias Register = @convention(c) (Device, Callback?) -> Void
  private typealias Start = @convention(c) (Device, Int32) -> Int32
  private typealias Stop = @convention(c) (Device) -> Int32
  private typealias SurfaceSize = @convention(c) (Device, UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>) -> Int32

  /// Called with nil touches when a frame can't be read.
  static var onFrame: ((Device, [Touch]?, Double) -> Void)?
  static var onReset: (() -> Void)?
  /// The untouched records, for --record. Set before starting devices.
  static var onRawFrame: ((Data, Double) -> Void)?

  private let createList: CreateList
  private let register: Register
  private let start: Start
  private let stop: Stop
  private let surfaceSize: SurfaceSize?
  private var list: CFArray?
  private var devices: [Device] = []
  private var pendingRestart: DispatchWorkItem?
  private var notificationPort: IONotificationPortRef?

  init?() {
    let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
    guard let handle = dlopen(path, RTLD_NOW),
          let createList = dlsym(handle, "MTDeviceCreateList"),
          let register = dlsym(handle, "MTRegisterContactFrameCallback"),
          let start = dlsym(handle, "MTDeviceStart"),
          let stop = dlsym(handle, "MTDeviceStop")
    else { return nil }
    self.createList = unsafeBitCast(createList, to: CreateList.self)
    self.register = unsafeBitCast(register, to: Register.self)
    self.start = unsafeBitCast(start, to: Start.self)
    self.stop = unsafeBitCast(stop, to: Stop.self)
    surfaceSize = dlsym(handle, "MTDeviceGetSensorSurfaceDimensions").map { unsafeBitCast($0, to: SurfaceSize.self) }
  }

  func startDevices() {
    guard let list = createList()?.takeRetainedValue() else { return }
    self.list = list
    for index in 0..<CFArrayGetCount(list) {
      guard let raw = CFArrayGetValueAtIndex(list, index) else { continue }
      let device = Device(mutating: raw)
      guard isTrackpad(device) else { continue }
      register(device) { device, touches, count, timestamp, _ in
        guard let device else { return 0 }
        let frame = TouchRecord.read(touches, count: Int(count))
        if Multitouch.onRawFrame != nil {
          let raw = touches.map { Data(bytes: $0, count: Int(count) * TouchRecord.stride) } ?? Data()
          DispatchQueue.main.async { Multitouch.onRawFrame?(raw, timestamp) }
        }
        DispatchQueue.main.async { Multitouch.onFrame?(device, frame, timestamp) }
        return 0
      }
      _ = start(device, 0)
      devices.append(device)
    }
    log("listening to \(devices.count) trackpad(s)")
  }

  /// Rebuild the device list shortly after wake or a device change.
  func scheduleRestart() {
    pendingRestart?.cancel()
    let work = DispatchWorkItem { [weak self] in
      guard let self else { return }
      for device in devices {
        _ = stop(device)
        register(device, nil)
      }
      devices = []
      list = nil
      Multitouch.onReset?()
      startDevices()
    }
    pendingRestart = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: work)
  }

  func watchForDeviceChanges() {
    guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
    notificationPort = port
    IONotificationPortSetDispatchQueue(port, .main)
    for kind in [kIOFirstMatchNotification, kIOTerminatedNotification] {
      var iterator: io_iterator_t = 0
      let result = IOServiceAddMatchingNotification(
        port, kind, IOServiceMatching("AppleMultitouchDevice"),
        { context, iterator in
          Multitouch.drain(iterator)
          Unmanaged<Multitouch>.fromOpaque(context!).takeUnretainedValue().scheduleRestart()
        },
        Unmanaged.passUnretained(self).toOpaque(), &iterator)
      // Notifications only arm once the existing entries are drained.
      if result == KERN_SUCCESS { Multitouch.drain(iterator) }
    }
  }

  private static func drain(_ iterator: io_iterator_t) {
    while case let entry = IOIteratorNext(iterator), entry != 0 { IOObjectRelease(entry) }
  }

  /// Magic Mice are in the list too. They are far narrower than any trackpad.
  private func isTrackpad(_ device: Device) -> Bool {
    guard let surfaceSize else { return true }
    var width: Int32 = 0
    var height: Int32 = 0
    _ = surfaceSize(device, &width, &height)
    log("found multitouch surface \(width / 100)x\(height / 100) mm")
    return width == 0 || width >= 8000
  }
}

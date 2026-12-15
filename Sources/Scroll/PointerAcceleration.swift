import Foundation
import IOKit.hid
import IOKit.hidsystem

/// Turns mouse pointer acceleration off (a fixed pointer speed) and back on.
/// The value before Scroll changed it is kept in UserDefaults, so it can be put back
/// when the setting goes off or Scroll quits.
enum PointerAcceleration {
    private static let key = kIOHIDMouseAccelerationType as NSString as CFString
    private static let savedKey = "savedPointerAcceleration"
    /// True while acceleration is off because of Scroll (not because of the user's own system setting).
    private static let changedKey = "pointerAccelerationChangedByScroll"
    private static let off: Int32 = -1

    private static var current: Int32? {
        let client = IOHIDEventSystemClientCreateSimpleClient(kCFAllocatorDefault)
        // This can be nil just after wake, while the HID system starts again.
        guard let value = IOHIDEventSystemClientCopyProperty(client, key) as? NSNumber else { return nil }
        return value.int32Value
    }

    private static func set(_ value: Int32) {
        let client = IOHIDEventSystemClientCreateSimpleClient(kCFAllocatorDefault)
        IOHIDEventSystemClientSetProperty(client, key, NSNumber(value: value) as CFNumber)
    }

    static func apply(off turnOff: Bool) {
        if turnOff {
            guard let value = current, value != off else { return }
            UserDefaults.standard.set(Int(value), forKey: savedKey)
            UserDefaults.standard.set(true, forKey: changedKey)
            set(off)
        } else {
            restore()
        }
    }

    /// Puts back the value from before Scroll turned acceleration off. Does nothing if Scroll did not change it.
    static func restore() {
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: changedKey) else { return }
        defaults.set(false, forKey: changedKey)
        if current == off { set(Int32(defaults.integer(forKey: savedKey))) }
    }
}

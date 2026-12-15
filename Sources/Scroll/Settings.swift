import Combine
import Foundation

/// How Scroll tells a mouse wheel from a trackpad or Magic Mouse.
enum WheelDetection: String, CaseIterable, Identifiable {
    /// The "continuous" flag: 0 for wheels with notches, 1 for trackpads.
    case standard
    /// Scroll phase and momentum fields, which only trackpads set. Try this when a mouse driver
    /// (for example Logitech Options) marks wheel events as continuous.
    case alternate
    var id: String { rawValue }
}

/// A copy of the settings that the scroll tap reads on its own thread.
struct ScrollOptions: Sendable {
    var isOn = true
    var reverseVertical = true
    var reverseHorizontal = false
    var fixedDistance = false
    var lines: Int64 = 3
    var detection = WheelDetection.alternate
}

/// All user settings, kept in UserDefaults.
final class Settings: ObservableObject {
    static let shared = Settings()
    private let defaults = UserDefaults.standard

    /// Main switch. Off: Scroll lets all scroll events through unchanged.
    @Published var isOn: Bool { didSet { save(isOn, "isOn") } }
    @Published var reverseVertical: Bool { didSet { save(reverseVertical, "reverseVertical") } }
    @Published var reverseHorizontal: Bool { didSet { save(reverseHorizontal, "reverseHorizontal") } }
    /// Each wheel notch scrolls `lines` lines, at any wheel speed (no scroll acceleration).
    @Published var fixedDistance: Bool { didSet { save(fixedDistance, "fixedDistance") } }
    @Published var lines: Int { didSet { save(lines, "lines") } }
    @Published var detection: WheelDetection { didSet { save(detection.rawValue, "detection") } }
    @Published var pointerAccelerationOff: Bool {
        didSet {
            save(pointerAccelerationOff, "pointerAccelerationOff")
            PointerAcceleration.apply(off: pointerAccelerationOff)
        }
    }
    @Published var showMenuBarIcon: Bool { didSet { save(showMenuBarIcon, "showMenuBarIcon") } }

    static let lineRange = 1...10

    private init() {
        defaults.register(defaults: [
            "isOn": true,
            "reverseVertical": true,
            "reverseHorizontal": false,
            "fixedDistance": false,
            "lines": 3,
            "detection": WheelDetection.alternate.rawValue,
            "pointerAccelerationOff": false,
            "showMenuBarIcon": true,
        ])
        isOn = defaults.bool(forKey: "isOn")
        reverseVertical = defaults.bool(forKey: "reverseVertical")
        reverseHorizontal = defaults.bool(forKey: "reverseHorizontal")
        fixedDistance = defaults.bool(forKey: "fixedDistance")
        lines = min(max(defaults.integer(forKey: "lines"), Self.lineRange.lowerBound), Self.lineRange.upperBound)
        detection = WheelDetection(rawValue: defaults.string(forKey: "detection") ?? "") ?? .alternate
        pointerAccelerationOff = defaults.bool(forKey: "pointerAccelerationOff")
        showMenuBarIcon = defaults.bool(forKey: "showMenuBarIcon")
    }

    var scrollOptions: ScrollOptions {
        ScrollOptions(
            isOn: isOn,
            reverseVertical: reverseVertical,
            reverseHorizontal: reverseHorizontal,
            fixedDistance: fixedDistance,
            lines: Int64(lines),
            detection: detection
        )
    }

    private func save(_ value: Any, _ key: String) {
        defaults.set(value, forKey: key)
        ScrollTap.shared.options = scrollOptions
    }
}

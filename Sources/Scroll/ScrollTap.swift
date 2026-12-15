import AppKit
import CoreGraphics
import os

/// Changes scroll events from mouse wheels. Trackpad and Magic Mouse events pass through unchanged.
/// Needs the Accessibility permission. The tap runs on its own thread, so a busy main thread
/// cannot slow down scrolling or make macOS turn the tap off.
final class ScrollTap: @unchecked Sendable {
    static let shared = ScrollTap()

    private let lockedOptions = OSAllocatedUnfairLock(initialState: ScrollOptions())
    var options: ScrollOptions {
        get { lockedOptions.withLock { $0 } }
        set { lockedOptions.withLock { $0 = newValue } }
    }

    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var runLoop: CFRunLoop?
    private var healthTimer: Timer?

    var isRunning: Bool { tap.map { CGEvent.tapIsEnabled(tap: $0) } ?? false }

    /// Returns false when macOS refuses the tap (the permission is not granted yet). Call on the main thread.
    @discardableResult
    func start() -> Bool {
        if tap != nil { return true }
        guard let newTap = makeTap() else { return false }
        startThreadIfNeeded()
        attach(newTap)

        // macOS turns a tap off after sleep, and sometimes under heavy input. Turn it on again.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.repair()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self?.repair() }
        }
        healthTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in self?.repair() }
        return true
    }

    /// Turns the tap on again. If macOS invalidated it, makes a new one.
    func repair() {
        guard let tap else { return }
        if CGEvent.tapIsEnabled(tap: tap) { return }
        CGEvent.tapEnable(tap: tap, enable: true)
        if CGEvent.tapIsEnabled(tap: tap) && CFMachPortIsValid(tap) { return }
        if let newTap = makeTap() { attach(newTap) }
    }

    private func makeTap() -> CFMachPort? {
        CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .tailAppendEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(1 << CGEventType.scrollWheel.rawValue),
            callback: { _, type, event, refcon in
                let me = Unmanaged<ScrollTap>.fromOpaque(refcon!).takeUnretainedValue()
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    if let tap = me.tap { CGEvent.tapEnable(tap: tap, enable: true) }
                } else if type == .scrollWheel {
                    ScrollTap.change(event, me.options)
                }
                return Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        )
    }

    private func startThreadIfNeeded() {
        guard runLoop == nil else { return }
        let ready = DispatchSemaphore(value: 0)
        let thread = Thread { [weak self] in
            self?.runLoop = CFRunLoopGetCurrent()
            ready.signal()
            // A run loop with no sources returns at once, so keep a port in it.
            RunLoop.current.add(NSMachPort(), forMode: .default)
            while true { CFRunLoopRun() }
        }
        thread.name = "Scroll tap"
        thread.qualityOfService = .userInteractive
        thread.start()
        ready.wait()
    }

    private func attach(_ newTap: CFMachPort) {
        guard let runLoop else { return }
        if let source { CFRunLoopRemoveSource(runLoop, source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        let newSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, newTap, 0)
        CFRunLoopAddSource(runLoop, newSource, .commonModes)
        CGEvent.tapEnable(tap: newTap, enable: true)
        CFRunLoopWakeUp(runLoop)
        tap = newTap
        source = newSource
    }

    // MARK: Event changes

    static func isWheel(_ event: CGEvent, _ detection: WheelDetection) -> Bool {
        switch detection {
        case .standard:
            return event.getIntegerValueField(.scrollWheelEventIsContinuous) == 0
        case .alternate:
            return event.getIntegerValueField(.scrollWheelEventMomentumPhase) == 0
                && event.getDoubleValueField(.scrollWheelEventScrollCount) == 0
                && event.getDoubleValueField(.scrollWheelEventScrollPhase) == 0
        }
    }

    static func change(_ event: CGEvent, _ options: ScrollOptions) {
        guard options.isOn, isWheel(event, options.detection) else { return }
        if options.fixedDistance {
            // Setting the line delta makes macOS calculate the pixel deltas again from it.
            for axis in Axis.allCases {
                let lines = event.getIntegerValueField(axis.lines)
                if lines != 0 { event.setIntegerValueField(axis.lines, value: lines.signum() * options.lines) }
            }
        }
        if options.reverseVertical { reverse(event, .vertical) }
        if options.reverseHorizontal { reverse(event, .horizontal) }
    }

    /// Reverses all three delta fields. Setting only the line delta would change the pixel deltas,
    /// so set the pixel deltas last to keep the exact speed.
    private static func reverse(_ event: CGEvent, _ axis: Axis) {
        let lines = event.getIntegerValueField(axis.lines)
        let fixed = event.getDoubleValueField(axis.fixed)
        let points = event.getIntegerValueField(axis.points)
        event.setIntegerValueField(axis.lines, value: -lines)
        event.setDoubleValueField(axis.fixed, value: -fixed)
        event.setIntegerValueField(axis.points, value: -points)
    }

    enum Axis: CaseIterable {
        case vertical, horizontal
        var lines: CGEventField { self == .vertical ? .scrollWheelEventDeltaAxis1 : .scrollWheelEventDeltaAxis2 }
        var fixed: CGEventField { self == .vertical ? .scrollWheelEventFixedPtDeltaAxis1 : .scrollWheelEventFixedPtDeltaAxis2 }
        var points: CGEventField { self == .vertical ? .scrollWheelEventPointDeltaAxis1 : .scrollWheelEventPointDeltaAxis2 }
    }
}

import AppKit
import Combine
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settings = Settings.shared
    private var statusItem: NSStatusItem?
    private var subscriptions: Set<AnyCancellable> = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        ScrollTap.shared.options = settings.scrollOptions
        settings.$showMenuBarIcon.sink { [unowned self] in setMenuBarIcon(visible: $0) }.store(in: &subscriptions)
        settings.$isOn.sink { [unowned self] in updateIcon(isOn: $0) }.store(in: &subscriptions)
        if settings.pointerAccelerationOff { PointerAcceleration.apply(off: true) }
        // Open at login is on by default. Register once; after that, the setting is the user's.
        if !UserDefaults.standard.bool(forKey: "didSetUpOpenAtLogin") {
            UserDefaults.standard.set(true, forKey: "didSetUpOpenAtLogin")
            try? SMAppService.mainApp.register()
        }

        let prompt = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(prompt)
        // The tap needs Accessibility. Retry until it is granted.
        if !ScrollTap.shared.start() {
            Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { timer in
                if AXIsProcessTrusted(), ScrollTap.shared.start() { timer.invalidate() }
            }
        }

        // The pointer setting can go back to the system value after wake. Apply it again.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                if Settings.shared.pointerAccelerationOff { PointerAcceleration.apply(off: true) }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        PointerAcceleration.restore()
    }

    /// Opening the app again (from Applications or Spotlight) shows the settings. This is the way back
    /// when the menu bar icon is hidden.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        SettingsWindow.shared.show()
        return true
    }

    private func setMenuBarIcon(visible: Bool) {
        if visible, statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            let menu = NSMenu()
            menu.delegate = self
            item.menu = menu
            statusItem = item
            updateIcon(isOn: settings.isOn)
        } else if !visible, let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
        }
    }

    private func updateIcon(isOn: Bool) {
        let name = isOn ? "computermouse.fill" : "computermouse"
        statusItem?.button?.image = NSImage(systemSymbolName: name, accessibilityDescription: "Scroll")
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let status: String
        if !AXIsProcessTrusted() {
            status = "Waiting for Accessibility permission…"
        } else if !settings.isOn {
            status = "Off"
        } else {
            var parts: [String] = []
            if settings.reverseVertical || settings.reverseHorizontal { parts.append("wheel reversed") }
            if settings.fixedDistance { parts.append("\(settings.lines) lines a notch") }
            status = parts.isEmpty ? "On, no wheel changes" : "On: " + parts.joined(separator: ", ")
        }
        let statusItem = NSMenuItem(title: status, action: nil, keyEquivalent: "")
        statusItem.isEnabled = false
        menu.addItem(statusItem)
        menu.addItem(.separator())

        let toggle = NSMenuItem(title: "Scroll is on", action: #selector(toggleOn), keyEquivalent: "")
        toggle.state = settings.isOn ? .on : .off
        menu.addItem(toggle)
        let reverse = NSMenuItem(title: "Reverse wheel", action: #selector(toggleReverse), keyEquivalent: "")
        reverse.state = settings.reverseVertical ? .on : .off
        menu.addItem(reverse)
        let fixed = NSMenuItem(title: "Fixed scroll distance", action: #selector(toggleFixed), keyEquivalent: "")
        fixed.state = settings.fixedDistance ? .on : .off
        menu.addItem(fixed)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Scroll", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        for item in menu.items where item.action != #selector(NSApplication.terminate(_:)) { item.target = self }
    }

    @objc private func toggleOn() { settings.isOn.toggle() }
    @objc private func toggleReverse() { settings.reverseVertical.toggle() }
    @objc private func toggleFixed() { settings.fixedDistance.toggle() }
    @objc private func openSettings() { SettingsWindow.shared.show() }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()

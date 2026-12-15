import AppKit
import Combine
import ServiceManagement
import SwiftUI

final class SettingsWindow {
    static let shared = SettingsWindow()
    private var window: NSWindow?

    func show() {
        if window == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView()))
            window.title = "Scroll Settings"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}

struct SettingsView: View {
    @ObservedObject private var settings = Settings.shared
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled
    @State private var accessibility = AXIsProcessTrusted()
    private let refresh = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section {
                Toggle("Scroll is on", isOn: $settings.isOn)
            } footer: {
                Text("Off: all scroll events pass through unchanged.").foregroundStyle(.secondary)
            }

            Section("Mouse wheel") {
                Toggle("Reverse vertical scrolling", isOn: $settings.reverseVertical)
                Toggle("Reverse horizontal scrolling", isOn: $settings.reverseHorizontal)
                Toggle("Fixed scroll distance (no scroll acceleration)", isOn: $settings.fixedDistance)
                Stepper(value: $settings.lines, in: Settings.lineRange) {
                    Text("Lines for each wheel notch: \(settings.lines)").monospacedDigit()
                }
                .disabled(!settings.fixedDistance)
                Picker("Wheel detection", selection: $settings.detection) {
                    Text("Standard").tag(WheelDetection.standard)
                    Text("Alternate").tag(WheelDetection.alternate)
                }
            }
            Text("Trackpad and Magic Mouse scrolling do not change: they keep the direction in System Settings. Try \"Alternate\" detection if Scroll changes your trackpad, or does not change your mouse (some mouse drivers cause this).")
                .font(.callout).foregroundStyle(.secondary)

            Section("Pointer") {
                Toggle("Turn off pointer acceleration", isOn: $settings.pointerAccelerationOff)
            }

            Section("General") {
                Toggle("Open at login", isOn: $openAtLogin)
                    .onChange(of: openAtLogin) { _, on in
                        try? on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                    }
                Toggle("Show menu bar icon", isOn: $settings.showMenuBarIcon)
                if !settings.showMenuBarIcon {
                    Text("To see these settings again, open Scroll from Applications.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                LabeledContent("Accessibility (required)") {
                    if accessibility {
                        Label("Granted", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Open System Settings") {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
        .onReceive(refresh) { _ in accessibility = AXIsProcessTrusted() }
    }
}

import AppKit
import SwiftUI

/// Opens the Settings and Calibration windows with plain AppKit.
///
/// SwiftUI's `openWindow` from a menu-bar-only app doesn't reliably create a
/// window, so we host the SwiftUI views in our own NSWindows. While a window is
/// open the app shows in the Dock and app switcher so it can take focus.
final class Windows: NSObject, NSWindowDelegate {
    static let shared = Windows()

    private var open: [String: NSWindow] = [:]

    func showSettings(_ model: AppModel) {
        show(id: "settings", title: "KnockKnock Settings", size: NSSize(width: 600, height: 720), resizable: true) {
            SettingsView(model: model)
        }
    }

    func showCalibration(_ model: AppModel) {
        show(id: "calibrate", title: "Calibrate KnockKnock", size: NSSize(width: 440, height: 300), resizable: false) {
            CalibrationView(model: model) { [weak self] in self?.close("calibrate") }
        }
    }

    func close(_ id: String) {
        open[id]?.close()
    }

    private func show<Content: View>(id: String, title: String, size: NSSize, resizable: Bool,
                                     content: () -> Content) {
        if let window = open[id] {
            bringToFront(window)
            return
        }
        let hosting = NSHostingController(rootView: content())
        hosting.sizingOptions = resizable ? [] : [.preferredContentSize]
        let window = NSWindow(contentViewController: hosting)
        window.title = title
        window.styleMask = [.titled, .closable, .miniaturizable]
        if resizable { window.styleMask.insert(.resizable) }
        if resizable { window.setContentSize(size) }
        window.isReleasedWhenClosed = false
        // Open on whatever desktop you're looking at, even over a full-screen app.
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        // A normal-level window over a full-screen app is drawn on top but
        // clicks still go to the app underneath. Floating fixes the hit order.
        window.level = .floating
        window.delegate = self
        window.identifier = NSUserInterfaceItemIdentifier(id)
        window.center()
        open[id] = window
        bringToFront(window)
    }

    private func bringToFront(_ window: NSWindow) {
        // Becoming a regular app takes a run-loop turn; activating in the same
        // turn can leave the window on screen but not taking clicks.
        NSApp.setActivationPolicy(.regular)
        window.makeKeyAndOrderFront(nil)
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
        }
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, let id = window.identifier?.rawValue else { return }
        open[id] = nil
        if open.isEmpty {
            // Back to a menu-bar-only app once the last window closes.
            DispatchQueue.main.async { NSApp.setActivationPolicy(.accessory) }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        if !FileManager.default.fileExists(atPath: AppConfig.fileURL.path) {
            // First launch: show setup instead of only a menu bar icon.
            Windows.shared.showSettings(AppModel.shared)
        }
    }

    /// Opening the app again (Finder, Spotlight, `open`) shows Settings.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        Windows.shared.showSettings(AppModel.shared)
        return false
    }
}

import AppKit

/// Writes clicks, focus changes and popup open/close to
/// ~/Library/Logs/KnockKnock.log, to debug clicks that never land.
enum Trace {
    private static let url = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/KnockKnock.log")
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()
    private static var observers: [Any] = []

    static func log(_ message: String) {
        let line = "\(formatter.string(from: Date())) \(message)\n"
        guard let data = line.data(using: .utf8) else { return }
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(data)
            try? handle.close()
        } else {
            try? data.write(to: url)
        }
    }

    static func start() {
        log("--- launch pid \(ProcessInfo.processInfo.processIdentifier)")
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            log("app became active")
        })
        observers.append(center.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { _ in
            log("app resigned active")
        })
        observers.append(center.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) { n in
            log("window became key: \(describe(n.object as? NSWindow))")
        })
        observers.append(center.addObserver(forName: NSWindow.didResignKeyNotification, object: nil, queue: .main) { n in
            log("window resigned key: \(describe(n.object as? NSWindow))")
        })
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { n in
            let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            log("frontmost app -> \(app?.localizedName ?? "?")")
        })
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseUp, .rightMouseDown]
        if let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { event in
            log("app got \(event.type == .leftMouseDown ? "mouseDown" : event.type == .leftMouseUp ? "mouseUp" : "rightMouseDown") in \(describe(event.window)) at \(point(NSEvent.mouseLocation))")
            return event
        }) { observers.append(local) }
        if let global = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown], handler: { _ in
            log("click elsewhere at \(point(NSEvent.mouseLocation))")
        }) { observers.append(global) }
    }

    private static func describe(_ window: NSWindow?) -> String {
        guard let window else { return "no window" }
        let title = window.title.isEmpty ? "untitled" : window.title
        return "\(type(of: window)) '\(title)' level \(window.level.rawValue)"
    }

    private static func point(_ p: NSPoint) -> String {
        String(format: "(%.0f, %.0f)", p.x, p.y)
    }
}

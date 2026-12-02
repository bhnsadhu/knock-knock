import Foundation

/// Knock history in ~/Library/Logs/KnockKnock.log: each knock, each pattern,
/// and why nothing fired when nothing did. Records knocks only, never keys or
/// clicks. Trimmed to the newest half once it passes 512 KB.
enum KnockLog {
    static let url = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/KnockKnock.log")

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm:ss.SSS"
        return f
    }()

    static func write(_ message: String) {
        guard let data = "\(formatter.string(from: Date())) \(message)\n".data(using: .utf8) else { return }
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            let size = (try? handle.seekToEnd()) ?? 0
            if size > 512 * 1024, let old = try? Data(contentsOf: url) {
                try? Data(old.suffix(256 * 1024)).write(to: url)
                _ = try? handle.seekToEnd()
            }
            try? handle.write(contentsOf: data)
        } else {
            try? data.write(to: url)
        }
    }
}

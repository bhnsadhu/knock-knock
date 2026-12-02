import Foundation
import KnockCore

enum ActionKind: String, Codable, CaseIterable, Identifiable {
    case none, shortcut, shell, keystroke, open

    var id: String { rawValue }

    var label: String {
        switch self {
        case .none: return "Nothing"
        case .shortcut: return "Shortcut"
        case .shell: return "Shell"
        case .keystroke: return "Keystroke"
        case .open: return "Open"
        }
    }

    var placeholder: String {
        switch self {
        case .none: return ""
        case .shortcut: return "Shortcut name"
        case .shell: return "say hello"
        case .keystroke: return "cmd+shift+4 or playpause"
        case .open: return "Safari, ~/Notes, or https://…"
        }
    }
}

struct TriggerAction: Codable, Equatable {
    var kind: ActionKind = .none
    var value = ""

    var summary: String {
        let v = value.trimmingCharacters(in: .whitespaces)
        switch kind {
        case .none: return "—"
        case .shortcut: return v.isEmpty ? "Shortcut" : "Shortcut: \(v)"
        case .shell: return "$ \(v)"
        case .keystroke: return "⌨ \(v)"
        case .open: return "Open \(v)"
        }
    }
}

enum TriggerSlot: String, Codable, CaseIterable, Identifiable {
    case left2, left3, right2, right3

    var id: String { rawValue }
    var side: Side { self == .left2 || self == .left3 ? .left : .right }
    var count: Int { self == .left2 || self == .right2 ? 2 : 3 }
    var title: String { "\(side == .left ? "Left" : "Right") ×\(count)" }

    static func slot(side: Side, count: Int) -> TriggerSlot? {
        allCases.first { $0.side == side && $0.count == count }
    }
}

/// Maps the 0…1 sensitivity slider to a knock threshold in g (log scale).
enum Sensitivity {
    static let firm = 0.5
    static let light = 0.01

    static func threshold(for value: Double) -> Double {
        exp(log(firm) + (log(light) - log(firm)) * value)
    }

    static func value(for threshold: Double) -> Double {
        min(max((log(threshold) - log(firm)) / (log(light) - log(firm)), 0), 1)
    }
}

struct AppConfig: Codable, Equatable {
    var enabled = true
    var threshold = 0.05
    var maxGap = 0.6
    var suppressWhileTyping = true
    var playSound = true
    var triggers: [String: TriggerAction] = [:]
    var sideModel: SideModel?
    /// Calibration knock features, kept so an improved classifier can retrain
    /// without asking you to knock again.
    var calibrationLeft: [[Double]]?
    var calibrationRight: [[Double]]?

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppConfig()
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? d.enabled
        threshold = try c.decodeIfPresent(Double.self, forKey: .threshold) ?? d.threshold
        maxGap = try c.decodeIfPresent(Double.self, forKey: .maxGap) ?? d.maxGap
        suppressWhileTyping = try c.decodeIfPresent(Bool.self, forKey: .suppressWhileTyping) ?? d.suppressWhileTyping
        playSound = try c.decodeIfPresent(Bool.self, forKey: .playSound) ?? d.playSound
        triggers = try c.decodeIfPresent([String: TriggerAction].self, forKey: .triggers) ?? d.triggers
        sideModel = try? c.decodeIfPresent(SideModel.self, forKey: .sideModel)
        calibrationLeft = try? c.decodeIfPresent([[Double]].self, forKey: .calibrationLeft)
        calibrationRight = try? c.decodeIfPresent([[Double]].self, forKey: .calibrationRight)
    }

    func action(for slot: TriggerSlot) -> TriggerAction {
        triggers[slot.rawValue] ?? TriggerAction()
    }

    static var fileURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("KnockKnock/config.json")
    }

    static func load() -> AppConfig {
        guard let data = try? Data(contentsOf: fileURL),
              let config = try? JSONDecoder().decode(AppConfig.self, from: data) else { return AppConfig() }
        return config
    }

    func save() {
        try? FileManager.default.createDirectory(at: Self.fileURL.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? encoder.encode(self).write(to: Self.fileURL, options: .atomic)
    }
}

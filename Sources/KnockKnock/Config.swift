import Foundation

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

/// Raw values keep the keys older configs saved ("left2", "left3").
enum TriggerSlot: String, Codable, CaseIterable, Identifiable {
    case twice = "left2"
    case thrice = "left3"

    var id: String { rawValue }
    var count: Int { self == .twice ? 2 : 3 }
    var title: String { self == .twice ? "Knock twice" : "Knock 3 times" }

    static func slot(count: Int) -> TriggerSlot? {
        allCases.first { $0.count == count }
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
        // Older versions had left/right triggers. Keep a right-hand action if the left one was empty.
        for (left, right) in [("left2", "right2"), ("left3", "right3")] {
            if (triggers[left]?.kind ?? .none) == .none, let old = triggers[right], old.kind != .none {
                triggers[left] = old
            }
            triggers[right] = nil
        }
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

/// Ready-made actions, so most people never type anything.
struct Preset: Identifiable {
    let title: String
    let kind: ActionKind
    let value: String
    var id: String { title }

    static let media: [Preset] = [
        Preset(title: "Play / Pause", kind: .keystroke, value: "playpause"),
        Preset(title: "Next track", kind: .keystroke, value: "next"),
        Preset(title: "Previous track", kind: .keystroke, value: "previous"),
        Preset(title: "Mute", kind: .keystroke, value: "mute"),
        Preset(title: "Volume up", kind: .keystroke, value: "volumeup"),
        Preset(title: "Volume down", kind: .keystroke, value: "volumedown"),
    ]

    static let system: [Preset] = [
        Preset(title: "Take a screenshot", kind: .keystroke, value: "cmd+shift+4"),
        Preset(title: "Lock screen", kind: .keystroke, value: "ctrl+cmd+q"),
    ]

    static func match(_ action: TriggerAction) -> Preset? {
        (media + system).first { $0.kind == action.kind && $0.value == action.value }
    }
}

extension TriggerAction {
    /// What the menu shows for the current choice.
    var displayName: String {
        let v = value.trimmingCharacters(in: .whitespaces)
        if kind == .none { return "Nothing" }
        if let preset = Preset.match(self) { return preset.title }
        switch kind {
        case .shortcut: return v.isEmpty ? "Shortcut" : v
        case .open where v.hasSuffix(".app"): return ((v as NSString).lastPathComponent as NSString).deletingPathExtension
        case .open: return "Open \(v)"
        default: return "Custom"
        }
    }

    /// Shell commands, other keystrokes and links need the text editor.
    var isCustom: Bool {
        switch kind {
        case .none, .shortcut: return false
        case .open: return !value.hasSuffix(".app")
        case .shell: return true
        case .keystroke: return Preset.match(self) == nil
        }
    }
}

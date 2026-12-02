import SwiftUI
import KnockCore

// Everything lives in the menu bar popover. Separate windows from a
// menu-bar-only app don't reliably take clicks over full-screen apps on
// macOS 26, while the popover always does.

extension AppModel.Health {
    var color: Color {
        switch self {
        case .ok: return .green
        case .warning: return .orange
        case .error: return .red
        }
    }
}

/// Live knock strength on a log scale, with the trigger threshold marked.
struct LevelMeter: View {
    var level: Double
    var threshold: Double

    private static let low = log10(0.002)
    private static let high = log10(1.0)

    private func position(_ value: Double) -> Double {
        min(max((log10(max(value, 0.002)) - Self.low) / (Self.high - Self.low), 0), 1)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule()
                    .fill(level > threshold ? Color.accentColor : Color.secondary.opacity(0.6))
                    .frame(width: max(geo.size.width * position(level), 4))
                Rectangle()
                    .fill(.red)
                    .frame(width: 2, height: geo.size.height + 4)
                    .offset(x: geo.size.width * position(threshold) - 1)
            }
        }
        .frame(height: 6)
        .accessibilityLabel("Knock strength")
        .accessibilityValue(String(format: "%.3f g, threshold %.3f g", level, threshold))
    }
}

/// The only views that read the 10 Hz sensor status, so nothing else redraws with it.
struct LiveMeter: View {
    let model: AppModel

    var body: some View {
        LevelMeter(level: model.status?.level ?? 0, threshold: model.status?.threshold ?? model.config.threshold)
    }
}

struct LiveStatus: View {
    let model: AppModel

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(model.health.color).frame(width: 7, height: 7)
            Text(model.statusText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
    }
}

// MARK: - Popover

struct MenuView: View {
    @Bindable var model: AppModel
    @State private var showMore = false

    private var needsAccessibility: Bool {
        !model.accessibilityTrusted && model.config.triggers.values.contains { $0.kind == .keystroke }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("KnockKnock").font(.headline)
                    LiveStatus(model: model)
                }
                Spacer()
                Toggle("Enabled", isOn: $model.config.enabled)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
            }

            if needsAccessibility {
                HStack {
                    Text("Key presses need permission.")
                        .font(.caption)
                    Spacer()
                    Button("Allow…") { model.requestAccessibility() }.controlSize(.small)
                }
                .padding(8)
                .background(.orange.opacity(0.15), in: RoundedRectangle(cornerRadius: 6))
            }

            TriggersPage(model: model)

            DisclosureGroup("More", isExpanded: $showMore) {
                MorePage(model: model).padding(.top, 8)
            }

            Divider()

            HStack {
                if let last = model.lastPattern {
                    Text("Last: \(last)").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }.controlSize(.small)
            }
        }
        .padding(14)
        .frame(width: 340)
    }
}

// MARK: - Triggers

struct TriggersPage: View {
    @Bindable var model: AppModel

    private func action(_ slot: TriggerSlot) -> Binding<TriggerAction> {
        let accessors = model.binding(for: slot)
        return Binding(get: accessors.get, set: accessors.set)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(TriggerSlot.allCases) { slot in
                TriggerRow(title: slot.title, action: action(slot),
                           shortcuts: model.shortcutNames,
                           highlighted: model.flash && model.lastSlot == slot) {
                    model.test(slot)
                }
            }
        }
        .onAppear { model.reloadShortcuts() }
    }
}

struct TriggerRow: View {
    let title: String
    @Binding var action: TriggerAction
    let shortcuts: [String]
    let highlighted: Bool
    let test: () -> Void

    @State private var editing = false

    private var showEditor: Bool { editing || action.isCustom }

    private func choose(_ kind: ActionKind, _ value: String) {
        editing = false
        action = TriggerAction(kind: kind, value: value)
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose"
        if panel.runModal() == .OK, let url = panel.url {
            choose(.open, url.path)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(title)
                    .foregroundStyle(highlighted ? Color.accentColor : .primary)
                Spacer()
                Menu {
                    Button("Nothing") { choose(.none, "") }
                    Divider()
                    Section("Media") {
                        ForEach(Preset.media) { p in Button(p.title) { choose(p.kind, p.value) } }
                    }
                    Section("System") {
                        ForEach(Preset.system) { p in Button(p.title) { choose(p.kind, p.value) } }
                    }
                    Divider()
                    if !shortcuts.isEmpty {
                        Menu("Run a Shortcut") {
                            ForEach(shortcuts, id: \.self) { name in Button(name) { choose(.shortcut, name) } }
                        }
                    }
                    Button("Open an app…") { chooseApp() }
                    Button("Something else…") {
                        editing = true
                        if action.kind == .none || action.kind == .shortcut { action = TriggerAction(kind: .shell, value: "") }
                    }
                } label: {
                    Text(editing ? "Something else" : action.displayName)
                }
                .fixedSize()
                if action.kind != .none {
                    Button(action: test) { Image(systemName: "play.fill") }
                        .buttonStyle(.borderless)
                        .help("Try it now")
                        .disabled(action.value.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            if showEditor {
                HStack(spacing: 6) {
                    Picker("Type", selection: $action.kind) {
                        Text("Command").tag(ActionKind.shell)
                        Text("Keys").tag(ActionKind.keystroke)
                        Text("App or link").tag(ActionKind.open)
                    }
                    .labelsHidden()
                    .fixedSize()
                    TextField(action.kind.placeholder, text: $action.value)
                        .textFieldStyle(.roundedBorder)
                }
                .controlSize(.small)
            }
        }
    }
}

// MARK: - More

struct MorePage: View {
    @Bindable var model: AppModel

    private var sensitivity: Binding<Double> {
        Binding(get: { Sensitivity.value(for: model.config.threshold) },
                set: { model.config.threshold = Sensitivity.threshold(for: $0) })
    }

    private var launchAtLogin: Binding<Bool> {
        Binding(get: { model.launchAtLogin }, set: { model.launchAtLogin = $0 })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Sensitivity")
                LiveMeter(model: model)
                HStack {
                    Text("Harder").font(.caption).foregroundStyle(.secondary)
                    Slider(value: sensitivity, in: 0...1)
                    Text("Softer").font(.caption).foregroundStyle(.secondary)
                }
                Text("A knock counts when the bar passes the red line.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Time between knocks")
                HStack {
                    Text("Quick").font(.caption).foregroundStyle(.secondary)
                    Slider(value: $model.config.maxGap, in: 0.3...1.0)
                    Text("Slow").font(.caption).foregroundStyle(.secondary)
                }
            }

            Toggle("Ignore knocks while typing", isOn: $model.config.suppressWhileTyping)
            Toggle("Play a sound", isOn: $model.config.playSound)
            Toggle("Open at login", isOn: launchAtLogin)

            if !model.log.isEmpty {
                Divider()
                ForEach(model.log.suffix(3).reversed()) { entry in
                    HStack(alignment: .firstTextBaseline) {
                        Text(entry.time, style: .time)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        Text(entry.text)
                            .font(.caption)
                            .lineLimit(2)
                    }
                }
            }
        }
        .controlSize(.small)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

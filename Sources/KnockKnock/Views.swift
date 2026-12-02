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
        !model.accessibilityTrusted && TriggerSlot.allCases.contains {
            let a = model.config.action(for: $0)
            return a.isOn && a.kind == .keystroke
        }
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

            if model.calibration != nil {
                CalibrationView(model: model)
            } else {
                if model.config.sideModel == nil {
                    Banner(text: "Teach it left from right first.", button: "Start") { model.startCalibration() }
                        .disabled(!model.connected)
                }
                if needsAccessibility {
                    Banner(text: "Key presses need permission.", button: "Allow…") { model.requestAccessibility() }
                }

                TriggersPage(model: model)

                Button {
                    showMore.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.right")
                            .rotationEffect(.degrees(showMore ? 90 : 0))
                            .font(.caption.weight(.semibold))
                        Text("More")
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)

                if showMore { MorePage(model: model) }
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

struct Banner: View {
    let text: String
    let button: String
    let action: () -> Void

    var body: some View {
        HStack {
            Text(text).font(.caption)
            Spacer()
            Button(button, action: action).controlSize(.small)
        }
        .padding(8)
        .background(.orange.opacity(0.15), in: RoundedRectangle(cornerRadius: 6))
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
                TriggerRow(slot: slot, action: action(slot), shortcuts: model.shortcutNames,
                           highlighted: model.flash && model.lastSlot == slot) {
                    model.test(slot)
                }
            }
        }
        .onAppear { model.reloadShortcuts() }
    }
}

/// One trigger: a switch, and once it's on, a menu to pick what it does.
struct TriggerRow: View {
    let slot: TriggerSlot
    @Binding var action: TriggerAction
    let shortcuts: [String]
    let highlighted: Bool
    let test: () -> Void

    private var isOn: Binding<Bool> {
        Binding(get: { action.isOn }, set: { on in
            if on && action.kind == .none {
                action = TriggerAction(kind: slot.defaultPreset.kind, value: slot.defaultPreset.value)
            } else {
                action.enabled = on
            }
        })
    }

    private func choose(_ kind: ActionKind, _ value: String) {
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
        HStack(spacing: 8) {
            Toggle(isOn: isOn) {
                Text(slot.title)
                    .foregroundStyle(highlighted ? Color.accentColor : .primary)
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            Spacer()
            if action.isOn {
                Menu {
                    Section("Media") {
                        ForEach(Preset.media) { p in Button(p.title) { choose(p.kind, p.value) } }
                    }
                    Section("System") {
                        ForEach(Preset.system) { p in Button(p.title) { choose(p.kind, p.value) } }
                    }
                    Divider()
                    if !shortcuts.isEmpty {
                        Menu("My Shortcuts") {
                            ForEach(shortcuts, id: \.self) { name in Button(name) { choose(.shortcut, name) } }
                        }
                    }
                    Button("An app…") { chooseApp() }
                } label: {
                    Text(action.displayName)
                }
                .fixedSize()
                Button(action: test) { Image(systemName: "play.fill") }
                    .buttonStyle(.borderless)
                    .help("Try it now")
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

            if let side = model.config.sideModel {
                HStack {
                    Text("Left / right: \(Int(side.accuracy * 100))% accurate")
                    Spacer()
                    Button("Redo") { model.startCalibration() }
                }
            }
        }
        .controlSize(.small)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Calibration

struct CalibrationView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 12) {
            if let session = model.calibration {
                switch session.step {
                case .left, .right: collecting(session)
                case .done: result(session)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private func collecting(_ session: CalibrationSession) -> some View {
        let isLeft = session.step == .left
        let count = isLeft ? session.left.count : session.right.count
        VStack(spacing: 12) {
            Text(isLeft ? "Knock on the left of the trackpad" : "Now knock on the right")
                .font(.headline)
            HStack(spacing: 10) {
                ForEach(0..<CalibrationSession.perSide, id: \.self) { i in
                    Circle()
                        .fill(i < count ? Color.accentColor : Color.secondary.opacity(0.25))
                        .frame(width: 14, height: 14)
                }
            }
            .animation(.snappy(duration: 0.2), value: count)
            Text("One knock a second, as hard as you normally would. Not counting? Knock a bit harder.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Cancel") { model.cancelCalibration() }
                Button("Undo last") { model.undoCalibrationTap() }
                    .disabled(session.left.isEmpty)
            }
            .controlSize(.small)
        }
    }

    @ViewBuilder
    private func result(_ session: CalibrationSession) -> some View {
        VStack(spacing: 10) {
            if let side = session.result {
                Label("Saved", systemImage: "checkmark.circle.fill")
                    .font(.headline)
                    .foregroundStyle(.green)
                Text(side.accuracy >= 0.8
                     ? "Left and right knocks look clearly different."
                     : "Left and right look alike. Knock nearer the outer edges, then try again.")
                    .font(.callout)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Not enough knocks to tell the sides apart.")
            }
            HStack {
                Button("Try again") { model.startCalibration() }
                Button("Done") { model.finishCalibration() }
                    .keyboardShortcut(.defaultAction)
            }
        }
    }
}

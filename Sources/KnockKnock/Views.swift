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
    enum Page: String, CaseIterable, Identifiable {
        case triggers = "Triggers"
        case calibrate = "Left / Right"
        case settings = "Settings"
        var id: String { rawValue }
    }

    @Bindable var model: AppModel
    @State private var page: Page = .triggers

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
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

            LiveMeter(model: model)

            Picker("Page", selection: $page) {
                ForEach(Page.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            Group {
                switch page {
                case .triggers: TriggersPage(model: model)
                case .calibrate: CalibrationView(model: model)
                case .settings: SettingsPage(model: model)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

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
        .frame(width: 380)
        .onAppear { Trace.log("popup opened") }
        .onDisappear { Trace.log("popup closed") }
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
        VStack(alignment: .leading, spacing: 12) {
            ForEach(TriggerSlot.allCases) { slot in
                TriggerRow(slot: slot, action: action(slot), shortcuts: model.shortcutNames,
                           highlighted: model.flash && model.lastSlot == slot) {
                    model.test(slot)
                }
            }
            Text("Keystroke: cmd+shift+4, playpause, next, volumeup, mute. Open: an app name, a file path or a URL. Shell runs as you with zsh.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if model.config.sideModel == nil {
                Text("Not calibrated yet, so every knock counts as left.")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .onAppear { model.reloadShortcuts() }
    }
}

struct TriggerRow: View {
    let slot: TriggerSlot
    @Binding var action: TriggerAction
    let shortcuts: [String]
    let highlighted: Bool
    let test: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(slot.title)
                    .font(.callout.monospaced().weight(.medium))
                    .foregroundStyle(highlighted ? Color.accentColor : .primary)
                Spacer()
                Picker("Action for \(slot.title)", selection: $action.kind) {
                    ForEach(ActionKind.allCases) { Text($0.label).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
                .controlSize(.small)
            }
            if action.kind != .none {
                HStack(spacing: 6) {
                    TextField(action.kind.placeholder, text: $action.value)
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.small)
                    if action.kind == .shortcut && !shortcuts.isEmpty {
                        Menu {
                            ForEach(shortcuts, id: \.self) { name in
                                Button(name) { action.value = name }
                            }
                        } label: {
                            Image(systemName: "list.bullet")
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                        .help("Pick a shortcut")
                    }
                    Button("Test", action: test)
                        .controlSize(.small)
                        .disabled(action.value.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

// MARK: - Settings

struct SettingsPage: View {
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
            HStack {
                Text("Accessibility")
                Spacer()
                if model.accessibilityTrusted {
                    Text("Granted").foregroundStyle(.secondary)
                } else {
                    Button("Grant…") { model.requestAccessibility() }.controlSize(.small)
                }
            }
            if !model.accessibilityTrusted {
                Text("Needed for keystroke actions and for ignoring knocks while you type.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if !model.connected {
                Text("The background service isn't running. Run scripts/install.sh.")
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            Divider()

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Sensitivity")
                    Spacer()
                    Text(String(format: "%.3f g", model.config.threshold))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Text("Firm").font(.caption).foregroundStyle(.secondary)
                    Slider(value: sensitivity, in: 0...1)
                    Text("Light").font(.caption).foregroundStyle(.secondary)
                }
                Text("Knocks must cross the red line on the meter.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Gap between knocks")
                    Spacer()
                    Text("\(Int(model.config.maxGap * 1000)) ms")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Slider(value: $model.config.maxGap, in: 0.3...1.0)
            }

            Toggle("Ignore knocks while typing or clicking", isOn: $model.config.suppressWhileTyping)
            Toggle("Play a sound when a trigger fires", isOn: $model.config.playSound)
            Toggle("Open at login", isOn: launchAtLogin)

            if !model.log.isEmpty {
                Divider()
                Text("Recent").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(model.log.suffix(4).reversed()) { entry in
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
    }
}

// MARK: - Calibration

struct CalibrationView: View {
    @Bindable var model: AppModel
    @State private var applyThreshold = true

    var body: some View {
        VStack(spacing: 12) {
            if let session = model.calibration {
                switch session.step {
                case .left, .right: collecting(session)
                case .done: result(session)
                }
            } else {
                intro
            }
        }
        .frame(maxWidth: .infinity)
        .onDisappear { model.cancelCalibration() }
    }

    private var intro: some View {
        VStack(spacing: 10) {
            if let side = model.config.sideModel {
                Text("Calibrated · \(Int(side.accuracy * 100))% accurate")
                    .font(.callout.weight(.semibold))
            }
            Text("Knock \(CalibrationSession.perSide) times on the palm rest left of the trackpad, then \(CalibrationSession.perSide) times on the right. About one knock a second, as hard as you normally will.")
                .font(.callout)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button(model.config.sideModel == nil ? "Start" : "Recalibrate") { model.startCalibration() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!model.connected)
                if model.config.sideModel != nil {
                    Button("Forget", role: .destructive) { model.resetCalibration() }
                }
            }
        }
    }

    @ViewBuilder
    private func collecting(_ session: CalibrationSession) -> some View {
        let isLeft = session.step == .left
        let count = isLeft ? session.left.count : session.right.count
        VStack(spacing: 12) {
            Text(isLeft ? "Knock on the LEFT palm rest" : "Now knock on the RIGHT palm rest")
                .font(.headline)
            HStack(spacing: 10) {
                ForEach(0..<CalibrationSession.perSide, id: \.self) { i in
                    Circle()
                        .fill(i < count ? Color.accentColor : Color.secondary.opacity(0.25))
                        .frame(width: 14, height: 14)
                }
            }
            .animation(.snappy(duration: 0.2), value: count)
            Text("Not counting? Raise sensitivity in Settings until knocks cross the red line.")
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
                Text("\(Int(side.accuracy * 100))% accurate")
                    .font(.title2.weight(.semibold))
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
            if let t = session.suggestedThreshold {
                Toggle(String(format: "Tune sensitivity to these knocks (%.3f g)", t), isOn: $applyThreshold)
                    .font(.callout)
            }
            HStack {
                Button("Try again") { model.startCalibration() }
                Button("Save") { model.saveCalibration(applyThreshold: applyThreshold) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(session.result == nil)
            }
        }
    }
}

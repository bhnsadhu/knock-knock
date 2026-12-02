import SwiftUI
import KnockCore

// MARK: - Shared pieces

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
                    .animation(.linear(duration: 0.08), value: level)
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

private func openWindow(_ id: String, _ action: OpenWindowAction) {
    action(id: id)
    NSApp.activate()
}

// MARK: - Menu bar popover

struct MenuView: View {
    @Bindable var model: AppModel
    @Environment(\.openWindow) private var openWindowAction

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("KnockKnock").font(.headline)
                    HStack(spacing: 6) {
                        Circle().fill(model.health.color).frame(width: 7, height: 7)
                        Text(model.statusText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
                Spacer()
                Toggle("Enabled", isOn: $model.config.enabled)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
            }

            LevelMeter(level: model.status?.level ?? 0, threshold: model.status?.threshold ?? model.config.threshold)

            VStack(alignment: .leading, spacing: 6) {
                ForEach(TriggerSlot.allCases) { slot in
                    HStack {
                        Text(slot.title)
                            .font(.callout.monospaced())
                            .foregroundStyle(model.flash && model.lastSlot == slot ? Color.accentColor : .primary)
                        Spacer(minLength: 12)
                        Text(model.config.action(for: slot).summary)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }

            if model.config.sideModel == nil {
                Text("Not calibrated yet, so every knock counts as left.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if let last = model.lastPattern {
                Text("Last: \(last)").font(.caption).foregroundStyle(.secondary)
            }

            Divider()

            HStack {
                Button("Settings…") { openWindow("settings", openWindowAction) }
                Button("Calibrate…") { openWindow("calibrate", openWindowAction) }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
            .controlSize(.small)
        }
        .padding(14)
        .frame(width: 310)
    }
}

// MARK: - Settings window

struct SettingsView: View {
    @Bindable var model: AppModel
    @Environment(\.openWindow) private var openWindowAction

    private var sensitivity: Binding<Double> {
        Binding(get: { Sensitivity.value(for: model.config.threshold) },
                set: { model.config.threshold = Sensitivity.threshold(for: $0) })
    }

    private var launchAtLogin: Binding<Bool> {
        Binding(get: { model.launchAtLogin }, set: { model.launchAtLogin = $0 })
    }

    private func action(_ slot: TriggerSlot) -> Binding<TriggerAction> {
        let accessors = model.binding(for: slot)
        return Binding(get: accessors.get, set: accessors.set)
    }

    var body: some View {
        Form {
            Section("Status") {
                LabeledContent("Knock detection") {
                    HStack(spacing: 6) {
                        Circle().fill(model.health.color).frame(width: 8, height: 8)
                        Text(model.statusText).multilineTextAlignment(.trailing)
                    }
                }
                if !model.connected {
                    Text("Install the background service with scripts/install.sh, which asks for your password once.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                LabeledContent("Accessibility") {
                    if model.accessibilityTrusted {
                        Text("Granted").foregroundStyle(.secondary)
                    } else {
                        Button("Grant…") { model.requestAccessibility() }
                    }
                }
            }

            Section {
                LabeledContent("Sensitivity") {
                    Slider(value: sensitivity, in: 0...1) {
                        EmptyView()
                    } minimumValueLabel: {
                        Text("Firm").font(.caption)
                    } maximumValueLabel: {
                        Text("Light").font(.caption)
                    }
                    .frame(width: 260)
                }
                VStack(alignment: .leading, spacing: 6) {
                    LevelMeter(level: model.status?.level ?? 0,
                               threshold: model.status?.threshold ?? model.config.threshold)
                    Text(String(format: "Knocks must reach the red line (%.3f g).", model.config.threshold))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
                LabeledContent("Gap between knocks") {
                    HStack {
                        Slider(value: $model.config.maxGap, in: 0.3...1.0).frame(width: 200)
                        Text("\(Int(model.config.maxGap * 1000)) ms")
                            .monospacedDigit()
                            .frame(width: 60, alignment: .trailing)
                    }
                }
                Toggle("Ignore knocks while typing or clicking", isOn: $model.config.suppressWhileTyping)
                Toggle("Play a sound when a trigger fires", isOn: $model.config.playSound)
            } header: {
                Text("Detection")
            }

            Section {
                ForEach(TriggerSlot.allCases) { slot in
                    TriggerRow(slot: slot, action: action(slot), shortcuts: model.shortcutNames) {
                        model.test(slot)
                    }
                }
            } header: {
                Text("Triggers")
            } footer: {
                Text("Keystroke: cmd+shift+4, ctrl+opt+right, playpause, next, volumeup, mute. Open: an app name, a file path or a URL. Shell commands run as you with zsh.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Left and right") {
                if let side = model.config.sideModel {
                    LabeledContent("Calibrated", value: "\(Int(side.accuracy * 100))% accurate on \(side.samples) knocks")
                } else {
                    Text("Not calibrated. Every knock counts as left until you calibrate.")
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Button(model.config.sideModel == nil ? "Calibrate…" : "Recalibrate…") {
                        openWindow("calibrate", openWindowAction)
                    }
                    if model.config.sideModel != nil {
                        Button("Forget calibration", role: .destructive) { model.resetCalibration() }
                    }
                }
            }

            Section("General") {
                Toggle("Open at login", isOn: launchAtLogin)
            }

            Section("Activity") {
                if model.log.isEmpty {
                    Text("Nothing yet. Knock twice to try it.").foregroundStyle(.secondary)
                } else {
                    ForEach(model.log.reversed()) { entry in
                        HStack(alignment: .firstTextBaseline) {
                            Text(entry.time, style: .time)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                            Text(entry.text).textSelection(.enabled)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 560, minHeight: 640)
        .onAppear { model.reloadShortcuts() }
    }
}

struct TriggerRow: View {
    let slot: TriggerSlot
    @Binding var action: TriggerAction
    let shortcuts: [String]
    let test: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text(slot.title)
                .font(.body.monospaced())
                .frame(width: 72, alignment: .leading)
            Picker("Action for \(slot.title)", selection: $action.kind) {
                ForEach(ActionKind.allCases) { Text($0.label).tag($0) }
            }
            .labelsHidden()
            .frame(width: 110)
            TextField(action.kind.placeholder, text: $action.value)
                .textFieldStyle(.roundedBorder)
                .disabled(action.kind == .none)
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
                .disabled(action.kind == .none || action.value.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }
}

// MARK: - Calibration window

struct CalibrationView: View {
    @Bindable var model: AppModel
    @State private var applyThreshold = true
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 18) {
            if let session = model.calibration {
                switch session.step {
                case .left, .right: collecting(session)
                case .done: result(session)
                }
            } else {
                intro
            }
        }
        .padding(28)
        .frame(width: 440)
        .onDisappear { model.cancelCalibration() }
    }

    private var intro: some View {
        VStack(spacing: 14) {
            Image(systemName: "hand.tap")
                .font(.system(size: 40))
                .foregroundStyle(.tint)
            Text("Teach KnockKnock left from right")
                .font(.title3.weight(.semibold))
            Text("Knock \(CalibrationSession.perSide) times on the palm rest left of the trackpad, then \(CalibrationSession.perSide) times on the right. Leave about a second between knocks and knock as hard as you normally will.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !model.connected {
                Text("The background service isn't running. Run scripts/install.sh first.")
                    .font(.callout)
                    .foregroundStyle(.red)
            }
            Button("Start") { model.startCalibration() }
                .keyboardShortcut(.defaultAction)
                .disabled(!model.connected)
        }
    }

    @ViewBuilder
    private func collecting(_ session: CalibrationSession) -> some View {
        let isLeft = session.step == .left
        let count = isLeft ? session.left.count : session.right.count
        VStack(spacing: 16) {
            Text(isLeft ? "Knock on the LEFT palm rest" : "Now knock on the RIGHT palm rest")
                .font(.title3.weight(.semibold))
            HStack(spacing: 10) {
                ForEach(0..<CalibrationSession.perSide, id: \.self) { i in
                    Circle()
                        .fill(i < count ? Color.accentColor : Color.secondary.opacity(0.25))
                        .frame(width: 16, height: 16)
                }
            }
            .animation(.snappy(duration: 0.2), value: count)
            LevelMeter(level: model.status?.level ?? 0, threshold: model.status?.threshold ?? model.config.threshold)
            Text("Knocks aren't counting? Raise the sensitivity in Settings until the bar crosses the red line.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Cancel") { model.cancelCalibration() }
                Button("Undo last knock") { model.undoCalibrationTap() }
                    .disabled(session.left.isEmpty)
            }
        }
    }

    @ViewBuilder
    private func result(_ session: CalibrationSession) -> some View {
        VStack(spacing: 14) {
            if let side = session.result {
                Text("\(Int(side.accuracy * 100))% accurate")
                    .font(.largeTitle.weight(.semibold))
                Text(side.accuracy >= 0.8
                     ? "Left and right knocks look clearly different."
                     : "Left and right look alike. Knock nearer the outer edges of the palm rests, then try again.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Not enough knocks to tell the sides apart.")
            }
            if let t = session.suggestedThreshold {
                Toggle(String(format: "Tune sensitivity to these knocks (%.3f g)", t), isOn: $applyThreshold)
            }
            HStack {
                Button("Try again") { model.startCalibration() }
                Button("Save") {
                    model.saveCalibration(applyThreshold: applyThreshold)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(session.result == nil)
            }
        }
    }
}

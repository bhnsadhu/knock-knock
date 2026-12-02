import SwiftUI

@main
struct KnockKnockApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            MenuView(model: model)
        } label: {
            Image(systemName: model.menuSymbol)
        }
        .menuBarExtraStyle(.window)

        Window("KnockKnock Settings", id: "settings") {
            SettingsView(model: model)
        }
        .defaultLaunchBehavior(.suppressed)
        .windowResizability(.contentMinSize)

        Window("Calibrate KnockKnock", id: "calibrate") {
            CalibrationView(model: model)
        }
        .defaultLaunchBehavior(.suppressed)
        .windowResizability(.contentSize)
    }
}

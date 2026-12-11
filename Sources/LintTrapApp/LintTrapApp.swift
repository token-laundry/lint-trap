import LintTrapKit
import SwiftUI

@main
struct LintTrapApp: App {
    /// One model for the whole app. Start with `--fake-data` to use fixed sample data.
    @State private var model = AppModel.forLaunch()
    /// Onboarding sheet state. Start with `--show-onboarding` to open it even after it was shown.
    @State private var onboarding = OnboardingModel()
    /// Background work behind the menu bar item: health checks, the daily quick scan, notifications.
    @State private var menuBar = MenuBarController()

    var body: some Scene {
        Window("Lint Trap", id: "main") {
            MainWindow()
                .environment(model)
                .environment(onboarding)
                .frame(minWidth: 720, minHeight: 460)
        }
        .commands {
            SidebarCommands(model: model)
        }

        Settings {
            SettingsView()
                .environment(model)
                .environment(onboarding)
                .environment(menuBar)
        }

        MenuBarScene(model: model, controller: menuBar)
    }
}

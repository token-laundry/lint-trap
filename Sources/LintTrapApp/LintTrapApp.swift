import LintTrapKit
import SwiftUI

@main
struct LintTrapApp: App {
    /// One model for the whole app. Start with `--fake-data` to use fixed sample data.
    @State private var model = AppModel.forLaunch()

    var body: some Scene {
        Window("Lint Trap", id: "main") {
            MainWindow()
                .environment(model)
                .frame(minWidth: 720, minHeight: 460)
        }
        .commands {
            SidebarCommands(model: model)
        }

        Settings {
            SettingsView()
                .environment(model)
        }
    }
}

import LintTrapKit
import SwiftUI

/// The Settings window. Every change is saved to `settings.json` right away by the app model.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(OnboardingModel.self) private var onboarding
    @Environment(MenuBarController.self) private var menuBar
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                // The description is part of the toggle's label, so no divider splits them.
                Toggle(isOn: $model.settings.notificationsEnabled) {
                    Text("Show notifications")
                    Text("Only when the disk gets tight or critical, or when something grows fast.")
                }
                Toggle(isOn: $model.settings.launchAtLogin) {
                    Text("Open at login")
                    Text(menuBar.loginItemCaption)
                }
            }
            Section {
                LabeledContent {
                    Button("Show Again") {
                        openWindow(id: "main")
                        onboarding.present()
                    }
                    .accessibilityLabel("Show onboarding again")
                } label: {
                    Text("Onboarding")
                    Text("What Lint Trap does, Full Disk Access, and the first scan.")
                }
            }
            if let error = model.settingsError {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
    }
}

#Preview {
    SettingsView()
        .environment(AppModel.preview())
        .environment(OnboardingModel(arguments: []))
        .environment(MenuBarController())
}

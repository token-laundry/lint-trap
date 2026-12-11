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
                Toggle("Show notifications", isOn: $model.settings.notificationsEnabled)
                Text("Only when the disk gets tight or critical, or when something grows fast.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section {
                Toggle("Check for new versions", isOn: $model.settings.versionCheckEnabled)
                Text("Asks GitHub Releases for the latest version. The only network request Lint Trap makes.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section {
                Toggle("Open at login", isOn: $model.settings.launchAtLogin)
                Text(menuBar.loginItemCaption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section {
                Button("Show onboarding again") {
                    openWindow(id: "main")
                    onboarding.present()
                }
                Text("What Lint Trap does, Full Disk Access, and the first scan.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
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

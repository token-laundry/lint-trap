import LintTrapKit
import SwiftUI

@main
struct LintTrapApp: App {
    var body: some Scene {
        WindowGroup("Lint Trap") {
            PlaceholderView()
                .frame(minWidth: 640, minHeight: 420)
        }
    }
}

private struct PlaceholderView: View {
    var body: some View {
        VStack(spacing: 8) {
            Text("Lint Trap")
                .font(.largeTitle)
            Text("Version \(LintTrapVersion.current)")
                .foregroundStyle(.secondary)
            Text("Nothing to see yet. The screens arrive with the app milestone.")
                .foregroundStyle(.secondary)
        }
        .padding()
    }
}

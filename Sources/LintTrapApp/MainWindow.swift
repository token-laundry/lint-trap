import LintTrapKit
import SwiftUI

/// The main window: sidebar with the four sections and the selected screen.
struct MainWindow: View {
    @Environment(AppModel.self) private var model
    @Environment(OnboardingModel.self) private var onboarding

    var body: some View {
        @Bindable var model = model
        @Bindable var onboarding = onboarding
        NavigationSplitView {
            List(SidebarItem.allCases, selection: $model.selection) { item in
                Label(item.title, systemImage: item.systemImage)
                    .tag(item)
            }
            .navigationSplitViewColumnWidth(min: 160, ideal: 180)
        } detail: {
            screen(for: model.selection)
                .navigationTitle(model.selection.title)
                .navigationSubtitle(model.isFakeData ? "Sample data" : "")
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ScanButton()
            }
        }
        .task { await model.start() }
        .onAppear { onboarding.presentOnLaunchIfNeeded(settings: model.settings) }
        .sheet(isPresented: $onboarding.isPresented, onDismiss: { model.settings.onboardingShown = true }) {
            OnboardingView()
                .environment(model)
                .environment(onboarding)
        }
    }

    @ViewBuilder
    private func screen(for item: SidebarItem) -> some View {
        switch item {
        case .overview: OverviewScreen()
        case .cleanUp: CleanUpScreen()
        case .explore: ExploreScreen()
        case .history: HistoryScreen()
        }
    }
}

/// Starts a scan, or shows progress and cancels while one runs.
private struct ScanButton: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.isScanning {
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("Scanning")
                Button("Stop", systemImage: "stop.fill") { model.cancelScan() }
                    .help("Stop the scan")
            }
        } else {
            Button("Scan", systemImage: "arrow.clockwise") { model.startScan() }
                .disabled(!model.canScan)
                .help(model.canScan ? "Scan the home folder" : "Scanning is not available in this build yet")
        }
    }
}

/// Command-1 to Command-4 switch sections, next to the sidebar commands in the View menu.
struct SidebarCommands: Commands {
    let model: AppModel

    var body: some Commands {
        CommandGroup(after: .sidebar) {
            Divider()
            ForEach(SidebarItem.allCases) { item in
                Button(item.title) { model.selection = item }
                    .keyboardShortcut(KeyEquivalent(item.keyEquivalent), modifiers: .command)
            }
            Divider()
        }
    }
}

#Preview {
    MainWindow()
        .environment(AppModel.preview())
        .environment(OnboardingModel(arguments: []))
        .frame(width: 800, height: 500)
}

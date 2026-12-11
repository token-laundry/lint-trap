import LintTrapKit
import SwiftUI

/// Treemap and outline over the full scan. Shows the last finished scan, also while a new one runs.
struct ExploreScreen: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let tree = model.tree {
            ExploreView(
                tree: tree, findings: model.findings, isFakeData: model.isFakeData, rootTitle: rootTitle(tree),
                cleanUp: model.cleanUp
            )
                // A new scan starts over at its root.
                .id(tree.scannedAt)
        } else {
            ContentUnavailableView {
                Label(SidebarItem.explore.title, systemImage: SidebarItem.explore.systemImage)
            } description: {
                Text(scanUnavailableReason(model) ?? "Nothing scanned yet. Click Scan to start.")
            }
        }
    }

    /// "Home" when the scan starts at the home folder, as it does by default.
    private func rootTitle(_ tree: SizeTree) -> String {
        let root = tree.root.url.standardizedFileURL.path
        let home = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL.path
        if root == home || (model.isFakeData && root == model.scanRoot.standardizedFileURL.path) {
            return "Home"
        }
        return tree.root.url.lastPathComponent
    }
}

#Preview {
    ExploreScreen()
        .environment(AppModel.preview())
        .frame(width: 900, height: 560)
}

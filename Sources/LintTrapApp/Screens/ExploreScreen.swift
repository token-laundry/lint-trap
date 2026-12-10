import LintTrapKit
import SwiftUI

/// Treemap and outline over the full scan. Placeholder until its own issue.
struct ExploreScreen: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        PlaceholderScreen(item: .explore, unavailableReason: scanUnavailableReason(model), facts: facts)
    }

    private var facts: [String] {
        guard let tree = model.tree else { return [] }
        return [
            "\(ByteFormat.string(tree.root.bytes)) in \(tree.root.children.count) top level folders",
            "\(model.skipped.count) folders could not be read",
        ]
    }
}

#Preview {
    ExploreScreen()
        .environment(AppModel.preview())
        .frame(width: 600, height: 400)
}

import SwiftUI

/// Free space over time and the action log. Placeholder until its own issue.
struct HistoryScreen: View {
    var body: some View {
        PlaceholderScreen(
            item: .history,
            unavailableReason: "History is not available in this build yet.",
            facts: []
        )
    }
}

#Preview {
    HistoryScreen()
        .frame(width: 600, height: 400)
}

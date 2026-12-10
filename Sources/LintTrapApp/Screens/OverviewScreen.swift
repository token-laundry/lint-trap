import LintTrapKit
import SwiftUI

/// Disk health, what can be reclaimed and what grew. Placeholder until its own issue.
struct OverviewScreen: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        PlaceholderScreen(item: .overview, unavailableReason: unavailableReason, facts: facts)
    }

    private var unavailableReason: String? {
        switch model.healthState {
        case .unavailable: "Disk health is not available in this build yet."
        case .loading: "Reading disk health."
        case .failed(let message): "Could not read disk health. \(message)"
        case .loaded: nil
        }
    }

    private var facts: [String] {
        guard let report = model.health else { return [] }
        let state = report.state.rawValue.capitalized
        var lines = ["\(state), \(ByteFormat.string(report.free)) free of \(ByteFormat.string(report.total))"]
        if let days = report.forecastDays {
            lines.append("Full in about \(days) days at this pace")
        }
        lines.append("\(report.topGrowers.count) growers this week")
        return lines
    }
}

#Preview {
    OverviewScreen()
        .environment(AppModel.preview())
        .frame(width: 600, height: 400)
}

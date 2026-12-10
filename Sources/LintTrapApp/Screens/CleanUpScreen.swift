import LintTrapKit
import SwiftUI

/// Findings grouped by tier, with selection and the confirmation sheet. Placeholder until its own issue.
struct CleanUpScreen: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        PlaceholderScreen(item: .cleanUp, unavailableReason: scanUnavailableReason(model), facts: facts)
    }

    private var facts: [String] {
        Tier.allCases.compactMap { tier in
            let matching = model.findings.filter { $0.rule.tier == tier }
            guard !matching.isEmpty else { return nil }
            let bytes = matching.reduce(Int64(0)) { $0 + $1.bytes }
            return "\(tier.title): \(matching.count) findings, \(ByteFormat.string(bytes))"
        }
    }
}

/// Shared empty state for screens that need a finished scan.
@MainActor
func scanUnavailableReason(_ model: AppModel) -> String? {
    switch model.scanState {
    case .unavailable: "Scanning is not available in this build yet."
    case .idle: "Nothing scanned yet. Click Scan to start."
    case .scanning: "Scanning."
    case .failed(let message): "The scan failed. \(message)"
    case .finished: nil
    }
}

#Preview {
    CleanUpScreen()
        .environment(AppModel.preview())
        .frame(width: 600, height: 400)
}

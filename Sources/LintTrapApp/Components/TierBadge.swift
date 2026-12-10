import LintTrapKit
import SwiftUI

extension Tier {
    /// Label shown in badges and lists.
    var title: String {
        switch self {
        case .safe: "Safe"
        case .review: "Review"
        case .manual: "Manual"
        }
    }

    /// The one color a tier uses everywhere, including the treemap.
    var color: Color {
        switch self {
        case .safe: .green
        case .review: .orange
        case .manual: .secondary
        }
    }
}

/// Small capsule with the tier name, as in the Clean up list.
struct TierBadge: View {
    let tier: Tier

    var body: some View {
        Text(tier.title)
            .font(.caption.weight(.medium))
            .foregroundStyle(tier.color)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(tier.color.opacity(0.15), in: Capsule())
            .accessibilityLabel("Tier: \(tier.title)")
    }
}

#Preview {
    HStack {
        ForEach(Tier.allCases, id: \.self) { TierBadge(tier: $0) }
    }
    .padding()
}

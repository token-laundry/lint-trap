import LintTrapKit
import SwiftUI

/// How full the disk is, how fast it fills, and how much can come back. Layout in section 10 of
/// docs/design.md, health model in section 6.
struct OverviewScreen: View {
    @Environment(AppModel.self) private var model
    @State private var volumeName = OverviewScreen.fallbackVolumeName

    /// Shown in fake data mode, and when the boot volume has no readable name.
    static let fallbackVolumeName = "Macintosh HD"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                if model.health?.smart == .failing {
                    SmartFailingBanner()
                }
                healthSection
                reclaimSection
                GrowersSection(growers: model.health?.topGrowers ?? [])
                CategorySection(shares: categoryShares, unavailableReason: reclaim.categoryReason)
                if let report = model.health {
                    DiskDetailsSection(report: report)
                }
                Divider()
                ScanStatusSection()
            }
            .padding(24)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task { volumeName = Self.readVolumeName(fake: model.isFakeData) }
    }

    // MARK: Sections

    @ViewBuilder
    private var healthSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(volumeName)
                    .font(.largeTitle.weight(.semibold))
                    .lineLimit(1)
                if let report = model.health {
                    if report.smart == .failing {
                        HealthStateBadge(title: "Back up now", color: .red)
                    } else {
                        HealthStateBadge(title: report.state.title, color: report.state.color)
                    }
                }
            }
            if let report = model.health {
                UsageSection(
                    segments: OverviewSummary.usageSegments(
                        total: report.total,
                        free: report.free,
                        safe: reclaim.totals?.safe ?? 0,
                        review: reclaim.totals?.review ?? 0
                    ),
                    findingsKnown: reclaim.totals != nil,
                    forecast: OverviewSummary.forecastText(days: report.forecastDays)
                )
            } else {
                healthUnavailable
            }
        }
    }

    @ViewBuilder
    private var healthUnavailable: some View {
        switch model.healthState {
        case .loading:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small).accessibilityHidden(true)
                Text("Reading disk health.").foregroundStyle(.secondary)
            }
        case .unavailable:
            Text("Disk health is not available in this build yet.")
                .foregroundStyle(.secondary)
        case .failed(let message):
            HStack(spacing: 12) {
                Text("Could not read disk health. \(message)")
                    .foregroundStyle(.secondary)
                Button("Try again") { Task { await model.refreshHealth() } }
            }
        case .loaded:
            EmptyView()
        }
    }

    private var reclaimSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("You can get back")
                .font(.headline)
            HStack(alignment: .top, spacing: 16) {
                card(.safe, buttonTitle: "Review and clean")
                card(.review, buttonTitle: "Take a look")
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func card(_ tier: Tier, buttonTitle: String) -> some View {
        let totals = reclaim.totals
        let bytes: Int64? = totals.map { tier == .safe ? $0.safe : $0.review }
        let count = totals.map { tier == .safe ? $0.safeCount : $0.reviewCount } ?? 0
        return ReclaimCard(
            tier: tier,
            bytes: bytes,
            count: count,
            unavailableReason: reclaim.cardReason,
            buttonTitle: buttonTitle
        ) {
            model.cleanUpTierFilter = tier
            model.selection = .cleanUp
        }
    }

    // MARK: Data

    private var reclaim: ReclaimStatus { ReclaimStatus(model: model) }

    private var categoryShares: [CategoryShare]? {
        guard reclaim.totals != nil, let tree = model.tree else { return nil }
        return OverviewSummary.categoryShares(findings: model.findings, scannedBytes: tree.root.bytes)
    }

    private static func readVolumeName(fake: Bool) -> String {
        if fake { return fallbackVolumeName }
        let values = try? URL(fileURLWithPath: "/").resourceValues(forKeys: [.volumeLocalizedNameKey])
        return values?.volumeLocalizedName ?? fallbackVolumeName
    }
}

#Preview("Sample data") {
    OverviewScreen()
        .environment(AppModel.preview())
        .frame(width: 720, height: 900)
}

import LintTrapKit
import SwiftUI

/// The confirmation sheet, then the progress of the run, then its results.
///
/// It lists every action of the plan with its method and its exact target, and holds the only
/// destructive button in the app. The button calls `CleanUpViewModel.confirm()`, which runs
/// the plan shown here and nothing else.
struct CleanUpSheet: View {
    let cleanUp: CleanUpViewModel

    var body: some View {
        VStack(spacing: 0) {
            switch cleanUp.phase {
            case .confirming:
                if let confirmation = cleanUp.confirmation {
                    confirming(confirmation)
                }
            case .running:
                running
            case .finished:
                if let outcome = cleanUp.outcome {
                    finished(outcome)
                }
            case .choosing:
                EmptyView()
            }
        }
        .frame(minWidth: 460, idealWidth: 620, maxWidth: 760, minHeight: 320, idealHeight: 520, maxHeight: 700)
        .interactiveDismissDisabled(cleanUp.phase == .running)
    }

    // MARK: Confirming

    private func confirming(_ confirmation: CleanUpConfirmation) -> some View {
        let count = confirmation.rows.count
        return VStack(spacing: 0) {
            header(
                "Review \(CleanUpText.count(count, "action"))",
                "About \(ByteFormat.string(confirmation.estimatedBytes)) by the sizes of the last scan. Only what is listed here is touched."
            )
            Divider()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(confirmation.rows) { row in
                        CleanUpActionRow(row: row, status: nil)
                        Divider().padding(.leading, 20)
                    }
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                if !confirmation.unavailableRuleNames.isEmpty {
                    Label(
                        "Left out, because the tool is not installed or there is nothing to remove: "
                            + confirmation.unavailableRuleNames.joined(separator: ", "),
                        systemImage: "info.circle"
                    )
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
                if confirmation.requiresDataLossAcknowledgement {
                    // Repeated here, so the warning is on screen even when its row is scrolled away.
                    Label(
                        "Loses data for good: " + confirmation.dataLossRuleNames.joined(separator: ", "),
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.callout)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
                    Toggle(
                        CleanUpText.dataLossAcknowledgement,
                        isOn: Binding(
                            get: { cleanUp.confirmation?.acknowledgedDataLoss ?? false },
                            set: { cleanUp.setAcknowledgedDataLoss($0) }
                        )
                    )
                    .toggleStyle(.checkbox)
                }
                HStack {
                    Spacer(minLength: 0)
                    Button("Cancel", role: .cancel) { cleanUp.cancelReview() }
                        .keyboardShortcut(.cancelAction)
                    // Not the default button on purpose: Return must never start a cleanup.
                    Button("Run \(CleanUpText.count(count, "action"))", role: .destructive) { cleanUp.confirm() }
                        .disabled(!cleanUp.canConfirm)
                        .help(
                            confirmation.requiresDataLossAcknowledgement && !confirmation.acknowledgedDataLoss
                                ? "Tick the box first" : "Removes what is listed above"
                        )
                }
            }
            .padding(20)
        }
    }

    // MARK: Running

    private var running: some View {
        let total = cleanUp.confirmation?.rows.count ?? 0
        let done = min(cleanUp.completedCount, total)
        return VStack(spacing: 16) {
            Spacer(minLength: 0)
            ProgressView(value: Double(done), total: Double(max(total, 1)))
                .accessibilityLabel("Cleanup progress")
                .accessibilityValue("\(done) of \(total) actions")
            Text("\(done) of \(CleanUpText.count(total, "action")) done")
                .monospacedDigit()
                .foregroundStyle(.secondary)
            Button("Stop") { cleanUp.stop() }
                .help("Stops before the next action. What is already done stays done.")
            Spacer(minLength: 0)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Finished

    private func finished(_ outcome: CleanUpOutcome) -> some View {
        let problems = outcome.problemCount
        let summary = problems == 0
            ? "\(CleanUpText.count(outcome.doneCount, "action")) done."
            : "\(outcome.doneCount) done, \(problems) not done. See each line below."
        return VStack(spacing: 0) {
            header("Cleanup finished", summary)
            HStack(alignment: .top, spacing: 12) {
                total(
                    "Freed now",
                    outcome.freedNow.map(ByteFormat.string) ?? "Not measured",
                    "Growth of free space on the disk during the run"
                )
                total(
                    "In Trash",
                    ByteFormat.string(outcome.movedToTrash),
                    "Freed when you empty the Trash"
                )
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 20)
            .padding(.bottom, 14)
            Divider()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(outcome.rows) { row in
                        CleanUpActionRow(row: row.row, status: .init(text: row.text, succeeded: row.succeeded))
                        Divider().padding(.leading, 20)
                    }
                }
            }
            Divider()
            HStack {
                Spacer(minLength: 0)
                Button("Done") { cleanUp.dismissResults() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(20)
        }
    }

    // MARK: Shared

    private func header(_ title: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.title2.weight(.semibold))
                .monospacedDigit()
                .accessibilityAddTraits(.isHeader)
            Text(subtitle)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
    }

    private func total(_ title: String, _ value: String, _ caption: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(caption)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine)
    }
}

/// One action on the sheet: method, rule, exact target and size. Before the run it carries the
/// data loss text, after the run how the action ended.
struct CleanUpActionRow: View {
    struct Status {
        let text: String
        let succeeded: Bool
    }

    let row: CleanUpPlanRow
    let status: Status?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if let status {
                Image(systemName: status.succeeded ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(status.succeeded ? .green : .orange)
                    .frame(width: 18)
                    .accessibilityLabel(status.succeeded ? "Done" : "Not done")
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(row.methodTitle)
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(.quaternary, in: Capsule())
                        .fixedSize()
                        .accessibilityLabel("Method: \(row.methodTitle)")
                    Text(row.ruleName)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(ByteFormat.string(row.action.estimatedBytes))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .fixedSize()
                }
                Text(row.target)
                    .font(.callout.monospaced())
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(row.target)
                    .textSelection(.enabled)
                if let status {
                    Text(status.text)
                        .font(.callout)
                        .foregroundStyle(status.succeeded ? .secondary : .primary)
                        .fixedSize(horizontal: false, vertical: true)
                } else if let dataLoss = row.dataLoss {
                    Label(dataLoss, systemImage: "exclamationmark.triangle.fill")
                        .font(.callout)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview("Confirmation") {
    let model = AppModel.preview()
    return CleanUpScreen()
        .environment(model)
        .frame(width: 720, height: 520)
}

import Foundation
import LintTrapKit

// Fake implementations of the LintTrapKit protocols for fake data mode and SwiftUI previews.
// They return fixed sample data and never read or change anything on disk.

/// Emits a few progress events, then the sample tree.
struct FakeScanner: Scanning {
    /// Pause between events, so the UI shows a running scan for a moment.
    var stepDelay: Duration = .milliseconds(150)

    func scan(_ root: URL, mode: ScanMode) -> AsyncStream<ScanEvent> {
        let delay = stepDelay
        return AsyncStream { continuation in
            let task = Task {
                let tree = SampleData.tree
                let steps = 5
                for step in 1...steps {
                    try? await Task.sleep(for: delay)
                    if Task.isCancelled { break }
                    let progress = ScanProgress(
                        entriesSeen: step * 40_000,
                        bytesSeen: tree.root.bytes / Int64(steps) * Int64(step),
                        currentPath: tree.root.children[(step - 1) % tree.root.children.count].url.path
                    )
                    continuation.yield(.progress(progress))
                }
                if !Task.isCancelled {
                    for path in tree.skipped {
                        continuation.yield(.skipped(path))
                    }
                    continuation.yield(.finished(tree))
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

/// Returns the sample findings for any tree.
struct FakeRuleMatcher: RuleMatching {
    func findings(in tree: SizeTree) async throws -> [Finding] {
        SampleData.findings
    }
}

/// Reports every action as done without doing anything. A dry run and a real run look the same.
struct FakeCleaner: Cleaning {
    func execute(_ plan: CleanPlan, dryRun: Bool) -> AsyncStream<ActionResult> {
        AsyncStream { continuation in
            for action in plan.actions {
                continuation.yield(ActionResult(action: action, outcome: .done))
            }
            continuation.finish()
        }
    }
}

/// Returns the sample health report.
struct FakeHealthReporter: HealthReporting {
    func report() async throws -> HealthReport {
        SampleData.healthReport
    }
}

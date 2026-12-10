import Foundation
import LintTrapKit

/// The `LintTrapKit` implementations the app talks to, one per protocol from section 12 of
/// docs/design.md. A nil service means this build has no implementation for it yet, and the
/// screens that need it show an empty state instead of numbers.
struct AppServices: Sendable {
    var scanner: (any Scanning)?
    var matcher: (any RuleMatching)?
    var cleaner: (any Cleaning)?
    var health: (any HealthReporting)?

    /// The real implementations. Each later issue replaces its nil with the engine it adds,
    /// for example `scanner: Scanner()` once the scanner lands.
    static var live: AppServices {
        AppServices(scanner: DiskScanner(), matcher: nil, cleaner: nil, health: (try? HistoryStore.defaultFileURL()).map { HealthReporter(history: HistoryStore(fileURL: $0)) })
    }

    /// Fixed sample data for UI work and SwiftUI previews. Never touches the disk.
    static var fake: AppServices {
        AppServices(
            scanner: FakeScanner(),
            matcher: FakeRuleMatcher(),
            cleaner: FakeCleaner(),
            health: FakeHealthReporter()
        )
    }
}

/// How the app was started.
struct LaunchOptions: Sendable, Equatable {
    /// Launch argument that switches on fake data mode: `LintTrap.app/Contents/MacOS/LintTrap --fake-data`.
    static let fakeDataArgument = "--fake-data"

    var useFakeData: Bool

    init(arguments: [String] = ProcessInfo.processInfo.arguments) {
        useFakeData = arguments.contains(Self.fakeDataArgument)
    }
}

// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LintTrap",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "LintTrapKit", targets: ["LintTrapKit"]),
        .executable(name: "linttrap", targets: ["linttrap"]),
    ],
    targets: [
        .target(
            name: "LintTrapKit",
            resources: [.copy("Resources/rules")]
        ),
        .executableTarget(
            name: "linttrap",
            dependencies: ["LintTrapKit"]
        ),
        .testTarget(
            name: "LintTrapKitTests",
            dependencies: ["LintTrapKit"]
        ),
    ]
)

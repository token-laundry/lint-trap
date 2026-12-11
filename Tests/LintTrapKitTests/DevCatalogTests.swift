import Foundation
import Testing

@testable import LintTrapKit

/// Fixture tests for the developer rules (languages, Apple dev, package managers):
/// one match and one non-match per rule. Trees are built by hand, nothing touches the disk.
@Suite struct DevCatalogTests {
    let home = URL(fileURLWithPath: "/Users/example", isDirectory: true)

    private func rule(_ id: String) throws -> Rule {
        try #require(try RuleCatalog.load(from: RuleFixtures.repoRulesDirectory).rule(id: id))
    }

    private func minSize(_ rule: Rule) throws -> Int64 {
        try #require(rule.minSize.flatMap(ByteSize.parse))
    }

    private func findings(_ rule: Rule, sizes: [String: Int64]) async throws -> [Finding] {
        let engine = RuleEngine(catalog: try RuleCatalog(rules: [rule]), home: home, sizer: EmptySizer(), runner: FakeRunner([:]))
        return await engine.evaluate(TreeBuilder.tree(home: home, sizes: sizes)).findings
    }

    /// Paths of the single finding's items, relative to home and sorted.
    private func matchedPaths(_ id: String, sizes: [String: Int64]) async throws -> (Finding, [String]) {
        let finding = try #require(try await findings(try rule(id), sizes: sizes).first)
        let prefix = home.path + "/"
        let paths = finding.items.map { String($0.url.path.dropFirst(prefix.count)) }.sorted()
        return (finding, paths)
    }

    private func noMatch(_ id: String, sizes: [String: Int64]) async throws -> Bool {
        try await findings(try rule(id), sizes: sizes).isEmpty
    }

    // MARK: catalog

    static let devRuleIds = [
        "npm.cache", "pnpm.store", "pip.cache", "uv.cache", "cargo.registry-cache", "golangci-lint.cache",
        "swiftpm.cache", "go.module-cache", "xcode.derived-data", "xcode.archives",
    ]

    @Test func devRulesLoadWithoutIssues() throws {
        let catalog = try RuleCatalog.load(from: RuleFixtures.repoRulesDirectory)
        for id in Self.devRuleIds {
            let rule = try #require(catalog.rule(id: id), "missing \(id)")
            #expect(RuleValidator.issues(for: rule).isEmpty, "\(id)")
            #expect(rule.minSize.flatMap(ByteSize.parse) != nil, "\(id)")
        }
    }

    @Test func tiersAndCategories() throws {
        let review: Set = ["xcode.archives"]
        let appleDev: Set = ["xcode.derived-data", "xcode.archives"]
        for id in Self.devRuleIds {
            let rule = try rule(id)
            #expect(rule.tier == (review.contains(id) ? .review : .safe), "\(id)")
            #expect(rule.category == (appleDev.contains(id) ? .appleDev : .languages), "\(id)")
        }
    }

    @Test func directDeletionIsNeverTheFallbackWhereTheOwnerToolForbidsIt() throws {
        // uv says its cache must not be modified directly; module cache files are read only;
        // deleting the whole pnpm store would remove more than prune does.
        for id in ["uv.cache", "go.module-cache", "pnpm.store"] {
            let rule = try rule(id)
            #expect(rule.remove.kind == .command, "\(id)")
            #expect(rule.remove.fallback == nil, "\(id)")
        }
    }

    // MARK: npm.cache

    @Test func npmCacheMatches() async throws {
        let size = try minSize(try rule("npm.cache"))
        let (finding, paths) = try await matchedPaths("npm.cache", sizes: [".npm/_cacache/content-v2": size, ".npm/_logs": size])
        #expect(paths == [".npm/_cacache"])
        #expect(finding.bytes == size)
        #expect(finding.preselected)
    }

    @Test func npmCacheDoesNotMatchLogsOrNpx() async throws {
        let size = try minSize(try rule("npm.cache")) * 4
        #expect(try await noMatch("npm.cache", sizes: [".npm/_logs": size, ".npm/_npx": size]))
    }

    // MARK: pnpm.store

    @Test func pnpmStoreMatches() async throws {
        let size = try minSize(try rule("pnpm.store"))
        let (finding, paths) = try await matchedPaths("pnpm.store", sizes: ["Library/pnpm/store/v10/files": size])
        #expect(paths == ["Library/pnpm/store"])
        #expect(finding.bytes == size)
    }

    @Test func pnpmStoreDoesNotMatchElsewhereOrWhenSmall() async throws {
        let size = try minSize(try rule("pnpm.store"))
        #expect(try await noMatch("pnpm.store", sizes: ["Library/pnpm/.tools": size * 2, "Library/Caches/pnpm": size * 2]))
        #expect(try await noMatch("pnpm.store", sizes: ["Library/pnpm/store/v10": size - 1]))
    }

    // MARK: pip.cache

    @Test func pipCacheMatchesHttpAndWheels() async throws {
        let size = try minSize(try rule("pip.cache"))
        let sizes: [String: Int64] = [
            "Library/Caches/pip/http-v2": size, "Library/Caches/pip/wheels": size, "Library/Caches/pip/selfcheck": size,
        ]
        let (finding, paths) = try await matchedPaths("pip.cache", sizes: sizes)
        #expect(paths == ["Library/Caches/pip/http-v2", "Library/Caches/pip/wheels"])
        #expect(finding.bytes == size * 2)
    }

    @Test func pipCacheDoesNotMatchOtherPipFiles() async throws {
        let size = try minSize(try rule("pip.cache")) * 4
        #expect(try await noMatch("pip.cache", sizes: ["Library/Caches/pip/selfcheck": size, "Library/Caches/pip-tools": size]))
    }

    // MARK: uv.cache

    @Test func uvCacheMatches() async throws {
        let size = try minSize(try rule("uv.cache"))
        let (_, paths) = try await matchedPaths("uv.cache", sizes: [".cache/uv/archive-v0": size])
        #expect(paths == [".cache/uv"])
    }

    @Test func uvCacheDoesNotMatchUvData() async throws {
        let size = try minSize(try rule("uv.cache")) * 4
        #expect(try await noMatch("uv.cache", sizes: [".local/share/uv/python": size, ".cache/pip": size]))
    }

    // MARK: cargo.registry-cache

    @Test func cargoRegistryCacheMatchesCacheAndSrc() async throws {
        let size = try minSize(try rule("cargo.registry-cache"))
        let sizes: [String: Int64] = [
            ".cargo/registry/cache/index.crates.io-0000": size, ".cargo/registry/src/index.crates.io-0000": size,
            ".cargo/registry/index": size, ".cargo/bin": size,
        ]
        let (finding, paths) = try await matchedPaths("cargo.registry-cache", sizes: sizes)
        #expect(paths == [".cargo/registry/cache", ".cargo/registry/src"])
        #expect(finding.bytes == size * 2)
    }

    @Test func cargoRegistryCacheDoesNotMatchIndexOrBinaries() async throws {
        let size = try minSize(try rule("cargo.registry-cache")) * 4
        #expect(try await noMatch("cargo.registry-cache", sizes: [".cargo/registry/index": size, ".cargo/bin": size, ".cargo/git/db": size]))
    }

    // MARK: golangci-lint.cache

    @Test func golangciLintCacheMatches() async throws {
        let size = try minSize(try rule("golangci-lint.cache"))
        let (_, paths) = try await matchedPaths("golangci-lint.cache", sizes: ["Library/Caches/golangci-lint/00": size])
        #expect(paths == ["Library/Caches/golangci-lint"])
    }

    @Test func golangciLintCacheDoesNotMatchWhenSmall() async throws {
        let size = try minSize(try rule("golangci-lint.cache"))
        #expect(try await noMatch("golangci-lint.cache", sizes: ["Library/Caches/golangci-lint": size - 1, "Library/Caches/go-build": size * 4]))
    }

    // MARK: swiftpm.cache

    @Test func swiftpmCacheMatches() async throws {
        let size = try minSize(try rule("swiftpm.cache"))
        let (_, paths) = try await matchedPaths(
            "swiftpm.cache", sizes: ["Library/Caches/org.swift.swiftpm/repositories": size, "Library/org.swift.swiftpm/security": size])
        #expect(paths == ["Library/Caches/org.swift.swiftpm"])
    }

    @Test func swiftpmCacheDoesNotMatchConfiguration() async throws {
        let size = try minSize(try rule("swiftpm.cache")) * 4
        #expect(try await noMatch("swiftpm.cache", sizes: ["Library/org.swift.swiftpm/configuration": size, "Library/org.swift.swiftpm/security": size]))
    }

    // MARK: go.module-cache

    @Test func goModuleCacheMatchesAndIsPreselectedLikeOtherDownloadCaches() async throws {
        let size = try minSize(try rule("go.module-cache"))
        let (finding, paths) = try await matchedPaths("go.module-cache", sizes: ["go/pkg/mod/cache/download": size, "go/bin": size])
        #expect(paths == ["go/pkg/mod"])
        #expect(finding.preselected)
    }

    @Test func goModuleCacheDoesNotMatchBuildCacheOrSources() async throws {
        let size = try minSize(try rule("go.module-cache")) * 4
        #expect(try await noMatch("go.module-cache", sizes: ["go/src/example": size, "Library/Caches/go-build": size, "go/pkg/sumdb": size]))
    }

    // MARK: xcode.derived-data

    @Test func xcodeDerivedDataMatches() async throws {
        let size = try minSize(try rule("xcode.derived-data"))
        let (finding, paths) = try await matchedPaths(
            "xcode.derived-data", sizes: ["Library/Developer/Xcode/DerivedData/App-abcdef": size, "Library/Developer/Xcode/Archives/2026-01-01": size])
        #expect(paths == ["Library/Developer/Xcode/DerivedData"])
        #expect(finding.preselected)
    }

    @Test func xcodeDerivedDataDoesNotMatchOtherXcodeFolders() async throws {
        let size = try minSize(try rule("xcode.derived-data")) * 4
        #expect(try await noMatch("xcode.derived-data", sizes: ["Library/Developer/Xcode/UserData": size, "Library/Developer/CoreSimulator/Devices": size]))
    }

    // MARK: xcode.archives

    @Test func xcodeArchivesMatchPerDayAndAreNotPreselected() async throws {
        let size = try minSize(try rule("xcode.archives"))
        let sizes: [String: Int64] = [
            "Library/Developer/Xcode/Archives/2026-01-05/App 05-01-2026, 10.00.xcarchive": size,
            "Library/Developer/Xcode/Archives/2026-02-10/App 10-02-2026, 11.00.xcarchive": size,
        ]
        let (finding, paths) = try await matchedPaths("xcode.archives", sizes: sizes)
        #expect(paths == ["Library/Developer/Xcode/Archives/2026-01-05", "Library/Developer/Xcode/Archives/2026-02-10"])
        #expect(finding.bytes == size * 2)
        #expect(!finding.preselected)
    }

    @Test func xcodeArchivesDoNotMatchElsewhere() async throws {
        let size = try minSize(try rule("xcode.archives")) * 4
        #expect(try await noMatch("xcode.archives", sizes: ["Library/Developer/Xcode/DerivedData/App": size, "Library/Developer/Archives/2026-01-05": size]))
    }
}

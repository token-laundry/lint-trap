import Foundation
import Testing

@testable import LintTrapKit

@Suite struct GitTrackedCheckTests {
    /// Any executable file will do as "git" when the runner is a fake.
    private static let stand = "/bin/echo"

    @Test func asksGitWithAnArgumentArrayAndAFixedEnvironment() throws {
        let runner = GitFakeRunner(stdout: "node_modules/a.js\0")
        let check = GitLsFilesCheck(runner: runner, executables: ["/nonexistent/git", Self.stand])

        #expect(try check.containsTrackedFiles(repository: "/repo", relativePath: "node_modules"))
        #expect(runner.calls == [[
            Self.stand, "-c", "core.fsmonitor=false", "-C", "/repo", "ls-files", "-z", "--", "node_modules",
        ]])
        #expect(runner.environment["GIT_LITERAL_PATHSPECS"] == "1")
        #expect(runner.environment["GIT_OPTIONAL_LOCKS"] == "0")
        #expect(runner.environment["GIT_CONFIG_NOSYSTEM"] == "1")
        #expect(runner.environment["GIT_CONFIG_GLOBAL"] == "/dev/null")
    }

    @Test func emptyOutputMeansNothingIsTracked() throws {
        let check = GitLsFilesCheck(runner: GitFakeRunner(), executables: [Self.stand])
        #expect(try !check.containsTrackedFiles(repository: "/repo", relativePath: "node_modules"))
    }

    @Test func failsWhenGitIsMissingOrFails() throws {
        let missing = GitLsFilesCheck(runner: GitFakeRunner(), executables: ["/nonexistent/git"])
        #expect(throws: GitCheckError.gitNotFound) {
            try missing.containsTrackedFiles(repository: "/repo", relativePath: "x")
        }
        let failing = GitLsFilesCheck(runner: GitFakeRunner(status: 128, stdout: "x"), executables: [Self.stand])
        #expect(throws: GitCheckError.gitFailed(128)) {
            try failing.containsTrackedFiles(repository: "/repo", relativePath: "x")
        }
    }

    @Test func standardLookupSkipsTheSystemShim() {
        #expect(!GitLsFilesCheck.standardExecutables.contains("/usr/bin/git"))
        #expect(GitLsFilesCheck.standardExecutables.allSatisfy { $0.hasPrefix("/") })
    }

    @Test func processRunnerPassesArgumentsWithoutAShell() throws {
        let runner = GitProcessRunner()
        let output = try runner.run("/bin/echo", arguments: ["a b", "$HOME", ";", "*"], environment: [:])
        #expect(output == GitCommandOutput(status: 0, stdout: Data("a b $HOME ; *\n".utf8)))
        #expect(throws: (any Error).self) {
            try runner.run("/nonexistent/tool", arguments: [], environment: [:])
        }
    }

    /// End to end against a real repository in a temporary directory, when git is installed.
    @Test func realGitTellsTrackedFromUntracked() throws {
        guard let git = GitLsFilesCheck.standardExecutables.first(where: { FileManager.default.isExecutableFile(atPath: $0) })
        else { return }
        let f = try FakeHome()
        let repository = try f.dir(f.h("work/app"))
        try f.file(repository + "/src/main.txt")
        try f.file(repository + "/node_modules/dep/index.txt")
        try f.file(repository + "/odd [name]*/file.txt")
        let runner = GitProcessRunner()
        let environment = GitLsFilesCheck.environment
        #expect(try runner.run(git, arguments: ["-C", repository, "init", "-q"], environment: environment).status == 0)
        #expect(try runner.run(git, arguments: ["-C", repository, "add", "src"], environment: environment).status == 0)

        let check = GitLsFilesCheck()
        #expect(try check.containsTrackedFiles(repository: repository, relativePath: "src"))
        #expect(try check.containsTrackedFiles(repository: repository, relativePath: "src/main.txt"))
        #expect(try !check.containsTrackedFiles(repository: repository, relativePath: "node_modules"))
        #expect(try !check.containsTrackedFiles(repository: repository, relativePath: "odd [name]*"))
        #expect(throws: GitCheckError.self) {
            try check.containsTrackedFiles(repository: f.h("work"), relativePath: "app")
        }

        // The same through the guard: the tracked directory is refused, the untracked one is not.
        let rule = Rules.paths("~/work/app/src", "~/work/app/node_modules")
        let guardUnderTest = f.makeGuard(git: check)
        #expect(f.decide(repository + "/src", rule, with: guardUnderTest).reason == .containsGitTrackedFiles)
        #expect(f.decide(repository + "/node_modules", rule, with: guardUnderTest).isAllowed)
    }
}

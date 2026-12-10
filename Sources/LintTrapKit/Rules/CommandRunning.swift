import Foundation

/// What a finished command printed.
public struct CommandOutput: Sendable, Equatable {
    public let exitCode: Int32
    public let stdout: String

    public init(exitCode: Int32, stdout: String) {
        self.exitCode = exitCode
        self.stdout = stdout
    }
}

public enum CommandRunnerError: Error, Sendable, Equatable {
    /// The executable is not in any of the fixed search directories.
    case toolNotFound(String)
    /// The process could not be started.
    case launchFailed(String)
    /// The command ran longer than allowed and was stopped.
    case timedOut
}

/// Runs an external tool. The first element is a bare tool name, the rest are arguments.
/// Never goes through a shell.
public protocol CommandRunning: Sendable {
    func run(_ arguments: [String]) async throws -> CommandOutput
}

/// Runs tools with `Process` and an argument array, looking the executable up in a fixed list of
/// directories instead of `PATH`.
public struct ProcessCommandRunner: CommandRunning {
    /// Where tools are looked up, in order.
    public static let defaultSearchDirectories: [URL] = [
        "/opt/homebrew/bin",
        "/usr/local/bin",
        "/usr/local/go/bin",
        "/Applications/Docker.app/Contents/Resources/bin",
        "/usr/bin",
        "/bin",
        "/usr/sbin",
        "/sbin",
    ].map { URL(fileURLWithPath: $0, isDirectory: true) }

    public let searchDirectories: [URL]
    public let timeout: TimeInterval

    public init(searchDirectories: [URL] = Self.defaultSearchDirectories, timeout: TimeInterval = 60) {
        self.searchDirectories = searchDirectories
        self.timeout = timeout
    }

    /// The executable for `tool`, or nil when it is not installed in a search directory.
    public func executable(for tool: String) -> URL? {
        guard !tool.isEmpty, !tool.contains("/") else { return nil }
        return searchDirectories
            .map { $0.appendingPathComponent(tool) }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    public func run(_ arguments: [String]) async throws -> CommandOutput {
        guard let tool = arguments.first else { throw CommandRunnerError.launchFailed("empty command") }
        guard let executable = executable(for: tool) else { throw CommandRunnerError.toolNotFound(tool) }
        let timeout = self.timeout
        return try await Task.detached {
            try Self.runBlocking(executable: executable, arguments: Array(arguments.dropFirst()), timeout: timeout)
        }.value
    }

    private static func runBlocking(executable: URL, arguments: [String], timeout: TimeInterval) throws -> CommandOutput {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        let stdout = Pipe()
        process.standardOutput = stdout
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            throw CommandRunnerError.launchFailed(error.localizedDescription)
        }
        let deadline = DispatchWorkItem { [process] in
            if process.isRunning { process.terminate() }
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: deadline)
        let data = stdout.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        deadline.cancel()
        if process.terminationReason == .uncaughtSignal, process.terminationStatus == SIGTERM {
            throw CommandRunnerError.timedOut
        }
        return CommandOutput(exitCode: process.terminationStatus, stdout: String(decoding: data, as: UTF8.self))
    }
}

/// Reads a size out of a tool's output.
public enum CommandSizeParser {
    /// The size in `output`.
    ///
    /// JSON output, either one object per line or an array of objects: the objects whose fields equal
    /// `filter` are selected and their `field` values summed. Text output: the size after `field:` on
    /// the first line that starts with it, or the first size anywhere when `field` is nil.
    /// Returns nil when no size can be found.
    public static func size(in output: String, field: String?, filter: [String: String]?) -> Int64? {
        if let objects = jsonObjects(output) {
            guard let field else { return nil }
            let selected = objects.filter { object in
                (filter ?? [:]).allSatisfy { key, value in object[key].map(stringValue) == value }
            }
            guard !selected.isEmpty else { return nil }
            var total: Int64 = 0
            for object in selected {
                guard let raw = object[field] else { return nil }
                if let number = raw as? NSNumber, !(raw is String) {
                    total += number.int64Value
                } else if let size = ByteSize.first(in: stringValue(raw)) {
                    total += size
                } else {
                    return nil
                }
            }
            return total
        }
        guard let field else { return ByteSize.first(in: output) }
        for line in output.split(whereSeparator: \.isNewline) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix(field) else { continue }
            let rest = trimmed.dropFirst(field.count).trimmingCharacters(in: .whitespaces)
            guard rest.hasPrefix(":") else { continue }
            return ByteSize.first(in: String(rest.dropFirst()))
        }
        return nil
    }

    private static func jsonObjects(_ output: String) -> [[String: Any]]? {
        let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first, first == "[" || first == "{" else { return nil }
        if first == "[" {
            guard let array = try? JSONSerialization.jsonObject(with: Data(trimmed.utf8)) as? [[String: Any]] else {
                return nil
            }
            return array
        }
        if let single = try? JSONSerialization.jsonObject(with: Data(trimmed.utf8)) as? [String: Any] {
            return [single]
        }
        var objects: [[String: Any]] = []
        for line in trimmed.split(whereSeparator: \.isNewline) where !line.allSatisfy(\.isWhitespace) {
            guard let object = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any] else {
                return nil
            }
            objects.append(object)
        }
        return objects
    }

    private static func stringValue(_ value: Any) -> String {
        if let string = value as? String { return string }
        return String(describing: value)
    }
}

import Foundation

/// Output of an external command.
public struct HealthCommandOutput: Sendable, Equatable {
    public let status: Int32
    public let stdout: Data
    public let stderr: Data

    public init(status: Int32, stdout: Data, stderr: Data = Data()) {
        self.status = status
        self.stdout = stdout
        self.stderr = stderr
    }

    public var stdoutText: String { String(decoding: stdout, as: UTF8.self) }
}

/// Runs an external tool. Injected so tests can replay recorded output.
public protocol HealthCommandRunning: Sendable {
    func run(_ executable: URL, arguments: [String]) async throws -> HealthCommandOutput
}

public enum CommandError: Error, Equatable {
    case failed(executable: String, status: Int32)
}

/// Runs a tool with `Process` and an argument array. Never through a shell.
public struct HealthProcessRunner: HealthCommandRunning {
    public init() {}

    public func run(_ executable: URL, arguments: [String]) async throws -> HealthCommandOutput {
        try await Task.detached(priority: .utility) {
            try Self.runBlocking(executable, arguments: arguments)
        }.value
    }

    private static func runBlocking(_ executable: URL, arguments: [String]) throws -> HealthCommandOutput {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        try process.run()

        // Drain stderr on another thread so a full pipe cannot block the child.
        let errBox = DataBox()
        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global(qos: .utility).async {
            errBox.data = errPipe.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }
        let out = outPipe.fileHandleForReading.readDataToEndOfFile()
        group.wait()
        process.waitUntilExit()
        return HealthCommandOutput(status: process.terminationStatus, stdout: out, stderr: errBox.data)
    }
}

private final class DataBox: @unchecked Sendable {
    var data = Data()
}

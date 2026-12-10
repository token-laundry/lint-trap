import Foundation
import LintTrapKit

let usage = """
    linttrap \(LintTrapVersion.current)

    Usage:
      linttrap --version
      linttrap --help

    Commands for status, scan, rules and clean are not implemented yet.
    """

let arguments = Array(CommandLine.arguments.dropFirst())

switch arguments.first {
case "--version", "-v":
    print(LintTrapVersion.current)
case "--help", "-h", nil:
    print(usage)
default:
    FileHandle.standardError.write(Data("linttrap: unknown argument '\(arguments[0])'\n\n\(usage)\n".utf8))
    exit(1)
}

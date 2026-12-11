import Foundation
import LintTrapKit

// Everything lives in LintTrapKit/CLI, where it is tested. This file only connects it to the process.
let code = await CLI.run(
    arguments: Array(CommandLine.arguments.dropFirst()),
    environment: .live(),
    output: .standard
)
exit(code)

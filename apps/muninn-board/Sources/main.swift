import Foundation
import MuninnBoard

// swift run muninn-board [--root <dir>] [--out <file>] [--no-github]
// Writes the plan board (docs/plan/README.md §2) as one HTML file. Never bundled.

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("muninn-board: \(message)\n".utf8))
    exit(1)
}

var root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
var output: URL?
var github = true

var arguments = Array(CommandLine.arguments.dropFirst())
while !arguments.isEmpty {
    let argument = arguments.removeFirst()
    switch argument {
    case "--root", "--out":
        guard !arguments.isEmpty else { fail("\(argument) needs a path") }
        let url = URL(fileURLWithPath: arguments.removeFirst())
        if argument == "--root" { root = url } else { output = url }
    case "--no-github":
        github = false
    case "-h", "--help":
        print("""
        usage: swift run muninn-board [--root <dir>] [--out <file>] [--no-github]

          Reads docs/plan/steps.json, docs/decisions.md, docs/proofs.md and the
          repository's GitHub issues (gh issue list), and writes the plan board as
          one HTML file (default: docs/plan/board.html).

          --root <dir>   the repository to read (default: the current directory)
          --out <file>   where to write the page
          --no-github    don't ask GitHub; steps that name an issue fall back to steps.json
        """)
        exit(0)
    default:
        fail("unknown argument \(argument); see --help")
    }
}

do {
    let checkout = root
    let summary = try Generator.run(
        root: root,
        output: output ?? root.appendingPathComponent(Generator.defaultOutput),
        issues: { github ? Generator.githubIssues(root: checkout) : .skipped })
    let board = summary.board
    print("Wrote \(summary.output.path)")
    print("Steps: \(board.views.count), done: \(board.views.filter(\.done).count)")
    if let id = board.next, let view = board.view(id) {
        print("Next: \(id) \(view.step.title)")
    } else {
        print("Next: nothing is ready")
    }
    print("Needs you: \(board.needsYou.count) (blocking now: \(board.blockingNow.count), later: \(board.later.count))")
    switch board.issues {
    case .read(let states): print("GitHub: read \(states.count) issues")
    case .unreachable(let reason): print("GitHub: issues couldn't be read (\(reason))")
    case .skipped: print("GitHub: not asked")
    }
    for view in board.views where view.disagrees {
        print("Differs: \(view.step.id) is \(view.step.status.rawValue) in steps.json; \(view.readings[0].name) says \(view.readings[0].text ?? "?")")
    }
} catch let error as BoardError {
    fail("\(error.message). No page was written.")
} catch {
    fail("\(error). No page was written.")
}

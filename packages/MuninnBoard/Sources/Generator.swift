import Foundation

/// Reads the plan and its records from a checkout and writes the page.
/// Reads only files under root and, through gh, the repository's issue list.
public enum Generator {
    public static let stepsPath = "docs/plan/steps.json"
    public static let defaultOutput = "docs/plan/board.html"

    public struct Summary: Sendable {
        public let board: Board
        public let output: URL
    }

    /// Throws a BoardError before anything is written when the plan or a record it names is
    /// missing or invalid. issues is called only when a step names an issue.
    public static func run(root: URL, output: URL, now: Date = Date(), issues: () -> IssueReading) throws -> Summary {
        func read(_ path: String) -> String? {
            try? String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
        }
        let stepsURL = root.appendingPathComponent(stepsPath)
        guard let data = try? Data(contentsOf: stepsURL) else {
            throw BoardError("\(stepsPath) not found (looked in \(root.path)); run from the repository root or pass --root")
        }
        let plan = try Plan.parse(data)

        func register(_ file: String, prefix: String, needed: Bool) throws -> Register {
            guard needed else { return Register(file: file) }
            guard let markdown = read(file) else { throw BoardError("\(file) not found, and a step names a record in it") }
            return try Register.parse(markdown: markdown, file: file, idPrefix: prefix)
        }
        let decisions = try register("docs/decisions.md", prefix: "D", needed: plan.steps.contains { $0.refs?.decision != nil })
        let proofs = try register("docs/proofs.md", prefix: "PROOF-", needed: plan.steps.contains { $0.refs?.proof != nil })
        let reading = plan.steps.contains { $0.refs?.issue != nil } ? issues() : .skipped

        var files: [String: String] = [:]
        var evidenceDates: [String: String] = [:]
        let manager = FileManager.default
        for step in plan.steps {
            for path in [step.goal, step.prompt].compactMap({ $0 }) {
                if let text = read(path) { files[path] = text }
            }
            if let path = step.evidence, manager.fileExists(atPath: root.appendingPathComponent(path).path) {
                files[path] = ""
                // An evidence folder with no date in its name: the newest dated folder inside it.
                let inside = (try? manager.contentsOfDirectory(atPath: root.appendingPathComponent(path).path)) ?? []
                if let newest = inside.filter({ $0.count == 10 && Board.date(in: $0) == $0 }).max() {
                    evidenceDates[path] = newest
                }
            }
        }

        let board = try Board.build(plan: plan, decisions: decisions, proofs: proofs, issues: reading, files: files, evidenceDates: evidenceDates)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        // Links to evidence are relative to the page, so they are only made when it is inside the checkout.
        let rootParts = root.standardizedFileURL.pathComponents
        let folderParts = output.standardizedFileURL.deletingLastPathComponent().pathComponents
        let rootHref = folderParts.starts(with: rootParts)
            ? String(repeating: "../", count: folderParts.count - rootParts.count)
            : nil
        let html = Page.render(board, generated: formatter.string(from: now), rootHref: rootHref)
        do {
            try manager.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
            try html.write(to: output, atomically: true, encoding: .utf8)
        } catch {
            throw BoardError("couldn't write \(output.path): \(error.localizedDescription)")
        }
        return Summary(board: board, output: output)
    }

    /// The states of the repository's issues, from gh issue list. Never throws: a missing gh,
    /// no network or no login all come back as unreachable, with the reason.
    public static func githubIssues(root: URL) -> IssueReading {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["gh", "issue", "list", "--state", "all", "--limit", "1000", "--json", "number,state"]
        process.currentDirectoryURL = root
        let out = Pipe()
        let err = Pipe()
        process.standardOutput = out
        process.standardError = err
        process.standardInput = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return .unreachable("gh couldn't be started")
        }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        let complaint = String(decoding: err.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let first = complaint.split(separator: "\n").first.map(String.init) ?? "gh exited with \(process.terminationStatus)"
            return .unreachable(first)
        }
        struct Issue: Decodable {
            let number: Int
            let state: String
        }
        guard let list = try? JSONDecoder().decode([Issue].self, from: data) else {
            return .unreachable("gh issue list gave something that isn't a list of issues")
        }
        return .read(Dictionary(list.map { ($0.number, $0.state) }, uniquingKeysWith: { first, _ in first }))
    }
}

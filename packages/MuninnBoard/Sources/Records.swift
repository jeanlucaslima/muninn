import Foundation

/// What a record says about whether a step is done.
public enum Verdict: Sendable, Equatable { case done, notDone, unclear }

/// The "## Register" table of docs/decisions.md or docs/proofs.md: id to status, as written.
public struct Register: Sendable, Equatable {
    public let file: String
    public let statuses: [String: String]

    public init(file: String, statuses: [String: String] = [:]) {
        self.file = file
        self.statuses = statuses
    }

    /// idPrefix is "D" or "PROOF-". Rows whose first cell is not such an id are skipped.
    public static func parse(markdown: String, file: String, idPrefix: String) throws -> Register {
        let lines = markdown.components(separatedBy: "\n")
        guard let heading = lines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == "## Register" }) else {
            throw BoardError("\(file) has no \"## Register\" section")
        }
        var table: [[String]] = []
        for line in lines[(heading + 1)...] {
            let text = line.trimmingCharacters(in: .whitespaces)
            if text.hasPrefix("|") {
                var cells = text.split(separator: "|", omittingEmptySubsequences: false)
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                cells.removeFirst()
                if cells.last == "" { cells.removeLast() }
                table.append(cells)
            } else if !table.isEmpty {
                break
            } else if text.hasPrefix("#") {
                break
            }
        }
        guard let header = table.first, let column = header.firstIndex(of: "Status") else {
            throw BoardError("\(file): the Register has no table with a Status column")
        }
        // A cell may hold a "|" of its own, so the last column is counted from the end.
        let statusIsLast = column == header.count - 1
        var statuses: [String: String] = [:]
        for cells in table.dropFirst() {
            guard let id = cells.first, Plan.isID(id, prefix: idPrefix) else { continue }
            guard let cell = statusIsLast ? cells.last : (cells.count > column ? cells[column] : nil), cells.count > 1 else {
                throw BoardError("\(file): the Register row for \(id) has no status")
            }
            let status = displayStatus(cell)
            guard !status.isEmpty else {
                throw BoardError("\(file): the Register row for \(id) has no status")
            }
            guard statuses.updateValue(status, forKey: id) == nil else {
                throw BoardError("\(file): the Register lists \(id) twice")
            }
        }
        return Register(file: file, statuses: statuses)
    }

    /// The bold words that open a status cell, or the whole cell when nothing is bold.
    static func displayStatus(_ cell: String) -> String {
        guard cell.hasPrefix("**"), let end = cell.dropFirst(2).range(of: "**") else { return cell }
        return String(cell.dropFirst(2)[..<end.lowerBound]).trimmingCharacters(in: .whitespaces)
    }
}

public enum Verdicts {
    /// Settled decisions are done; a hypothesis or an open question is not. "Revised" says a
    /// decision changed, not that a step about it is finished, so it is left unclear.
    public static func decision(_ status: String) -> Verdict {
        let text = status.lowercased()
        if text.contains("pending proof") { return .notDone }
        if ["open", "under development"].contains(where: text.hasPrefix) { return .notDone }
        if ["accepted", "deferred", "rejected"].contains(where: text.hasPrefix) { return .done }
        return .unclear
    }

    /// docs/proofs.md "Statuses": only Passed is done.
    public static func proof(_ status: String) -> Verdict {
        let word = status.lowercased().prefix { $0.isLetter }
        if word == "passed" { return .done }
        if ["proposed", "running", "failed", "inconclusive", "deferred", "stale"].contains(String(word)) { return .notDone }
        return .unclear
    }

    public static func issue(_ state: String) -> Verdict {
        switch state.uppercased() {
        case "CLOSED": return .done
        case "OPEN": return .notDone
        default: return .unclear
        }
    }
}

/// What reading GitHub's issues gave.
public enum IssueReading: Sendable, Equatable {
    /// Issue number to state ("OPEN", "CLOSED").
    case read([Int: String])
    case unreachable(String)
    /// Not asked for: no step names an issue, or --no-github.
    case skipped
}

public enum RecordSource: Sendable, Equatable {
    case issue(Int)
    case proof(String)
    case decision(String)
}

/// One record a step names, and what it said. text is nil when it couldn't be read.
public struct RecordReading: Sendable, Equatable {
    public let source: RecordSource
    public let text: String?
    public let verdict: Verdict?

    public var name: String {
        switch source {
        case .issue(let number): return "issue #\(number)"
        case .proof(let id): return "\(id) in docs/proofs.md"
        case .decision(let id): return "\(id) in docs/decisions.md"
        }
    }
}

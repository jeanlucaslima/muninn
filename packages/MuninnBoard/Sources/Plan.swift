import Foundation

/// A problem that stops the board from being written. The message names it.
public struct BoardError: Error, Equatable, CustomStringConvertible {
    public let message: String
    public init(_ message: String) { self.message = message }
    public var description: String { message }
}

public enum TrackState: String, Decodable, Sendable { case active, parked }
public enum Kind: String, Decodable, Sendable { case build, docs, proof, decision, human, review }
public enum Status: String, Decodable, Sendable { case todo, doing, done }

public struct Track: Decodable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let state: TrackState
    public let gives: String
}

/// The record a step is tracked by. When one is named, it decides the status.
public struct Refs: Decodable, Sendable, Equatable {
    public let decision: String?
    public let proof: String?
    public let issue: Int?
}

public struct Step: Decodable, Sendable, Equatable {
    public let id: String
    public let track: String
    public let kind: Kind
    public let title: String
    public let gives: String
    public let deps: [String]
    public let status: Status
    public let needsYou: String?
    public let extraMile: Bool?
    public let refs: Refs?
    public let evidence: String?
    public let goal: String?
    public let prompt: String?
    public let note: String?

    enum CodingKeys: String, CodingKey {
        case id, track, kind, title, gives, deps, status, refs, evidence, goal, prompt, note
        case needsYou = "needs_you"
        case extraMile = "extra_mile"
    }
}

/// docs/plan/steps.json, read and checked. The format is docs/plan/README.md §3.
public struct Plan: Sendable, Equatable {
    public let updated: String?
    public let tracks: [Track]
    public let steps: [Step]

    private struct File: Decodable {
        let updated: String?
        let tracks: [Track]
        let steps: [Step]
    }

    private static let topKeys: Set<String> = ["version", "updated", "order", "tracks", "steps"]
    private static let trackKeys: Set<String> = ["id", "name", "state", "gives"]
    private static let stepKeys: Set<String> = [
        "id", "track", "kind", "title", "gives", "deps", "status", "needs_you", "extra_mile",
        "refs", "evidence", "goal", "prompt", "note",
    ]
    private static let refKeys: Set<String> = ["decision", "proof", "issue"]

    /// Throws a BoardError naming the first problem found. Nothing is repaired or assumed.
    public static func parse(_ data: Data) throws -> Plan {
        let raw: Any
        do {
            raw = try JSONSerialization.jsonObject(with: data)
        } catch {
            let detail = (error as NSError).userInfo[NSDebugDescriptionErrorKey] as? String ?? error.localizedDescription
            throw BoardError("steps.json is not valid JSON: \(detail.trimmingCharacters(in: CharacterSet(charactersIn: ". ")))")
        }
        try checkKeys(raw)

        let file: File
        do {
            file = try JSONDecoder().decode(File.self, from: data)
        } catch let error as DecodingError {
            throw BoardError("steps.json is invalid: \(describe(error))")
        }
        let plan = Plan(updated: file.updated, tracks: file.tracks, steps: file.steps)
        try plan.validate()
        return plan
    }

    /// A misspelled field would otherwise be dropped without a word.
    private static func checkKeys(_ raw: Any) throws {
        guard let top = raw as? [String: Any] else {
            throw BoardError("steps.json is invalid: the top level is not an object")
        }
        func unknown(_ object: Any?, _ allowed: Set<String>, _ place: String) throws {
            guard let dict = object as? [String: Any] else { return }
            if let key = dict.keys.sorted().first(where: { !allowed.contains($0) }) {
                throw BoardError("steps.json is invalid: \(place) has an unknown field \"\(key)\"")
            }
        }
        try unknown(top, topKeys, "the top level")
        for (i, track) in ((top["tracks"] as? [Any]) ?? []).enumerated() {
            try unknown(track, trackKeys, "tracks[\(i)]")
        }
        for (i, step) in ((top["steps"] as? [Any]) ?? []).enumerated() {
            let name = ((step as? [String: Any])?["id"] as? String) ?? "steps[\(i)]"
            try unknown(step, stepKeys, name)
            try unknown((step as? [String: Any])?["refs"], refKeys, "\(name) refs")
        }
    }

    private static func describe(_ error: DecodingError) -> String {
        func place(_ path: [CodingKey]) -> String {
            let text = path.map { $0.intValue.map { "[\($0)]" } ?? ".\($0.stringValue)" }.joined()
            return text.hasPrefix(".") ? String(text.dropFirst()) : text
        }
        switch error {
        case .keyNotFound(let key, let context):
            let at = place(context.codingPath)
            return "\(at.isEmpty ? "the top level" : at) has no \"\(key.stringValue)\""
        case .typeMismatch(_, let context), .valueNotFound(_, let context), .dataCorrupted(let context):
            return "\(place(context.codingPath)): \(context.debugDescription)"
        @unknown default:
            return "\(error)"
        }
    }

    private func validate() throws {
        var trackIDs = Set<String>()
        for track in tracks where !trackIDs.insert(track.id).inserted {
            throw BoardError("steps.json is invalid: track id \(track.id) is used twice")
        }
        var stepIDs = Set<String>()
        for step in steps where !stepIDs.insert(step.id).inserted {
            throw BoardError("steps.json is invalid: step id \(step.id) is used twice")
        }
        for step in steps {
            guard trackIDs.contains(step.track) else {
                throw BoardError("steps.json is invalid: \(step.id) is in track \(step.track), which doesn't exist")
            }
            guard Plan.isID(step.id, prefix: step.track + "-") else {
                throw BoardError("steps.json is invalid: the id \(step.id) is not \(step.track)- and a number")
            }
            for dep in step.deps {
                guard dep != step.id else {
                    throw BoardError("steps.json is invalid: \(step.id) depends on itself")
                }
                guard stepIDs.contains(dep) else {
                    throw BoardError("steps.json is invalid: \(step.id) depends on \(dep), which doesn't exist")
                }
            }
            for path in [step.goal, step.prompt, step.evidence].compactMap({ $0 }) {
                guard !path.hasPrefix("/"), !path.hasPrefix("~"), !path.split(separator: "/").contains("..") else {
                    throw BoardError("steps.json is invalid: \(step.id) names \(path), which is not a path inside this repository")
                }
            }
        }
        if let cycle = findCycle() {
            throw BoardError("steps.json is invalid: the dependencies form a cycle: \(cycle.joined(separator: " → "))")
        }
    }

    static func isID(_ text: String, prefix: String) -> Bool {
        guard text.hasPrefix(prefix) else { return false }
        let rest = text.dropFirst(prefix.count)
        return !rest.isEmpty && rest.allSatisfy { $0.isASCII && $0.isNumber }
    }

    private func findCycle() -> [String]? {
        let deps = Dictionary(uniqueKeysWithValues: steps.map { ($0.id, $0.deps) })
        var finished = Set<String>()
        var path: [String] = []
        func visit(_ id: String) -> [String]? {
            if finished.contains(id) { return nil }
            if let at = path.firstIndex(of: id) { return Array(path[at...]) + [id] }
            path.append(id)
            for dep in deps[id] ?? [] {
                if let cycle = visit(dep) { return cycle }
            }
            path.removeLast()
            finished.insert(id)
            return nil
        }
        for step in steps {
            if let cycle = visit(step.id) { return cycle }
        }
        return nil
    }
}

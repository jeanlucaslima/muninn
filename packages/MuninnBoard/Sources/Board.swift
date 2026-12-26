import Foundation

public enum StepState: String, Sendable { case done, ready, queued }

/// A file a step points at: not named, named but absent, or read.
public enum Doc: Sendable, Equatable {
    case none
    case missing(String)
    case present(path: String, text: String)
}

public struct StepView: Sendable {
    public let step: Step
    public let track: Track
    public let state: StepState
    /// Every record the step names, in the order they decide: issue, proof, decision.
    public let readings: [RecordReading]
    /// True when the first record decided the status; false when steps.json did.
    public let recordDecides: Bool
    /// The record and steps.json say different things. The record is what is shown.
    public let disagrees: Bool
    /// Dependencies that aren't done, in the order the step lists them.
    public let blockers: [String]
    /// Steps that list this one as a dependency, in file order.
    public let dependents: [String]
    public let goal: Doc
    public let prompt: Doc
    public let evidenceExists: Bool
    /// Steps that aren't done and can't be until this one is, directly or through others.
    public let waiting: Int
    /// The day a done step was done, when a record says: the deciding record's date, or the
    /// date in its evidence path. Nil when nothing records it.
    public let doneOn: String?

    public var done: Bool { state == .done }
    public var waitsOnYou: Bool {
        !done && (step.needsYou != nil || step.kind == .decision || step.kind == .human)
    }

    /// done, ready, queued, waiting on you or decision. Extra mile is shown beside it.
    public var label: String {
        switch state {
        case .done: return "done"
        case .queued: return "queued"
        case .ready:
            if step.kind == .decision { return "decision" }
            return waitsOnYou ? "waiting on you" : "ready"
        }
    }
}

public struct Board: Sendable {
    public let plan: Plan
    /// In file order.
    public let views: [StepView]
    /// The first ready step of the first active track that has one, in file order.
    public let next: String?
    /// Steps that aren't done and need the maintainer; ready ones first, then track and file order.
    public let needsYou: [String]
    /// Needs you, in an active track and not an extra mile. Most steps waiting first.
    public let blockingNow: [String]
    /// Needs you, in a parked track or an extra mile. Most steps waiting first.
    public let later: [String]
    public let issues: IssueReading

    private let index: [String: Int]

    public func view(_ id: String) -> StepView? { index[id].map { views[$0] } }
    public func views(in track: Track) -> [StepView] { views.filter { $0.step.track == track.id } }

    /// One sentence on why a queued step can't start. Nil for any other step.
    public func whyNot(_ id: String) -> String? {
        guard let view = view(id), view.state == .queued else { return nil }
        let many = view.blockers.count > 1
        return "Comes after \(Board.list(view.blockers)), which \(many ? "aren't" : "isn't") done."
    }

    /// The first YYYY-MM-DD in a text, or nil.
    static func date(in text: String) -> String? {
        let characters = Array(text)
        guard characters.count >= 10 else { return nil }
        for start in 0...(characters.count - 10) {
            let slice = characters[start..<(start + 10)]
            let ok = slice.enumerated().allSatisfy { index, character in
                (index == 4 || index == 7) ? character == "-" : (character.isASCII && character.isNumber)
            }
            if ok { return String(slice) }
        }
        return nil
    }

    static func list(_ items: [String]) -> String {
        guard items.count > 1 else { return items.first ?? "" }
        return items.dropLast().joined(separator: ", ") + " and " + items[items.count - 1]
    }

    /// files holds the contents of every goal, prompt and evidence path that exists, by path.
    public static func build(
        plan: Plan,
        decisions: Register = Register(file: "docs/decisions.md"),
        proofs: Register = Register(file: "docs/proofs.md"),
        issues: IssueReading = .skipped,
        files: [String: String] = [:],
        evidenceDates: [String: String] = [:]
    ) throws -> Board {
        var done: [String: Bool] = [:]
        var readings: [String: [RecordReading]] = [:]
        var decided: [String: Bool] = [:]

        for step in plan.steps {
            var found: [RecordReading] = []
            if let number = step.refs?.issue {
                if case .read(let states) = issues {
                    guard let state = states[number] else {
                        throw BoardError("\(step.id) names issue #\(number), which GitHub doesn't list")
                    }
                    found.append(RecordReading(source: .issue(number), text: state.lowercased(), verdict: Verdicts.issue(state)))
                } else {
                    found.append(RecordReading(source: .issue(number), text: nil, verdict: nil))
                }
            }
            if let id = step.refs?.proof {
                guard let status = proofs.statuses[id] else {
                    throw BoardError("\(step.id) names \(id), which isn't in the Register of \(proofs.file)")
                }
                found.append(RecordReading(source: .proof(id), text: status, verdict: Verdicts.proof(status)))
            }
            if let id = step.refs?.decision {
                guard let status = decisions.statuses[id] else {
                    throw BoardError("\(step.id) names \(id), which isn't in the Register of \(decisions.file)")
                }
                found.append(RecordReading(source: .decision(id), text: status, verdict: Verdicts.decision(status)))
            }
            readings[step.id] = found
            if let verdict = found.first?.verdict, verdict != .unclear {
                done[step.id] = verdict == .done
                decided[step.id] = true
            } else {
                done[step.id] = step.status == .done
                decided[step.id] = false
            }
        }

        var dependents: [String: [String]] = [:]
        for step in plan.steps {
            for dep in step.deps { dependents[dep, default: []].append(step.id) }
        }
        func waiting(on id: String) -> Int {
            var seen = Set<String>()
            var stack = dependents[id] ?? []
            while let other = stack.popLast() {
                if seen.insert(other).inserted { stack += dependents[other] ?? [] }
            }
            return seen.filter { done[$0] != true }.count
        }

        let tracks = Dictionary(uniqueKeysWithValues: plan.tracks.map { ($0.id, $0) })
        var views: [StepView] = []
        for step in plan.steps {
            guard let track = tracks[step.track] else { continue } // Plan.parse has checked this
            let isDone = done[step.id] == true
            let blockers = step.deps.filter { done[$0] != true }
            func doc(_ path: String?) -> Doc {
                guard let path else { return .none }
                return files[path].map { .present(path: path, text: $0) } ?? .missing(path)
            }
            views.append(StepView(
                step: step,
                track: track,
                state: isDone ? .done : (blockers.isEmpty ? .ready : .queued),
                readings: readings[step.id] ?? [],
                recordDecides: decided[step.id] == true,
                disagrees: decided[step.id] == true && isDone != (step.status == .done),
                blockers: blockers,
                dependents: plan.steps.filter { $0.deps.contains(step.id) }.map(\.id),
                goal: doc(step.goal),
                prompt: doc(step.prompt),
                evidenceExists: step.evidence.map { files[$0] != nil } ?? false,
                waiting: waiting(on: step.id),
                doneOn: !isDone ? nil : (
                    (decided[step.id] == true ? readings[step.id]?.first?.text.flatMap(Board.date(in:)) : nil)
                        ?? step.evidence.flatMap { Board.date(in: $0) ?? evidenceDates[$0] })
            ))
        }

        var next: String?
        for track in plan.tracks where track.state == .active {
            if let first = views.first(where: { $0.step.track == track.id && $0.state == .ready }) {
                next = first.step.id
                break
            }
        }

        let trackOrder = Dictionary(uniqueKeysWithValues: plan.tracks.enumerated().map { ($1.id, $0) })
        let needsYou = views.enumerated()
            .filter { $1.waitsOnYou }
            .sorted { a, b in
                let ka = (a.element.state == .ready ? 0 : 1, trackOrder[a.element.step.track] ?? 0, a.offset)
                let kb = (b.element.state == .ready ? 0 : 1, trackOrder[b.element.step.track] ?? 0, b.offset)
                return ka < kb
            }
            .map(\.element.step.id)

        func byWaiting(_ ids: [String]) -> [String] {
            // needsYou is already ready-first, then track and file order; the sort is stable.
            ids.enumerated().sorted { a, b in
                let wa = views.first { $0.step.id == a.element }?.waiting ?? 0
                let wb = views.first { $0.step.id == b.element }?.waiting ?? 0
                return wa != wb ? wa > wb : a.offset < b.offset
            }.map(\.element)
        }
        func isLater(_ id: String) -> Bool {
            guard let view = views.first(where: { $0.step.id == id }) else { return false }
            return view.track.state == .parked || view.step.extraMile == true
        }

        return Board(
            plan: plan, views: views, next: next, needsYou: needsYou,
            blockingNow: byWaiting(needsYou.filter { !isLater($0) }),
            later: byWaiting(needsYou.filter(isLater)),
            issues: issues,
            index: Dictionary(uniqueKeysWithValues: views.enumerated().map { ($1.step.id, $0) }))
    }
}

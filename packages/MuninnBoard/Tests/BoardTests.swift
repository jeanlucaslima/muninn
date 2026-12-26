import Testing
import Foundation
import MuninnBoard

// Synthetic plans, plus the repository's own docs/decisions.md and docs/proofs.md.
// Nothing here reaches GitHub: issue states are passed in.

let threeTracks = """
[{"id":"A","name":"Alpha","state":"active","gives":"Alpha gives"},
 {"id":"B","name":"Beta","state":"active","gives":"Beta gives"},
 {"id":"P","name":"Later","state":"parked","gives":"Later gives"}]
"""

/// One step as JSON. The track is the id's prefix; extra is appended as raw fields.
func step(_ id: String, deps: [String] = [], status: String = "todo", kind: String = "build", _ extra: String = "") -> String {
    let track = id.split(separator: "-")[0]
    let list = deps.map { "\"\($0)\"" }.joined(separator: ",")
    return """
    {"id":"\(id)","track":"\(track)","kind":"\(kind)","title":"Title \(id)","gives":"Gives \(id)","deps":[\(list)],"status":"\(status)"\(extra)}
    """
}

func planJSON(_ steps: [String], tracks: String = threeTracks) -> Data {
    Data("{\"version\":1,\"updated\":\"2026-12-26\",\"tracks\":\(tracks),\"steps\":[\(steps.joined(separator: ","))]}".utf8)
}

func board(
    _ steps: [String], decisions: [String: String] = [:], proofs: [String: String] = [:],
    issues: IssueReading = .skipped, files: [String: String] = [:]
) throws -> Board {
    try Board.build(
        plan: Plan.parse(planJSON(steps)),
        decisions: Register(file: "docs/decisions.md", statuses: decisions),
        proofs: Register(file: "docs/proofs.md", statuses: proofs),
        issues: issues, files: files)
}

/// The BoardError message a throwing call gives, or "" when it doesn't throw.
func problem(_ body: () throws -> Void) -> String {
    do {
        try body()
        return ""
    } catch let error as BoardError {
        return error.message
    } catch {
        return "unexpected: \(error)"
    }
}

let repositoryRoot = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

func temporaryRoot(steps: Data?) throws -> URL {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("muninn-board-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: root.appendingPathComponent("docs/plan"), withIntermediateDirectories: true)
    if let steps { try steps.write(to: root.appendingPathComponent("docs/plan/steps.json")) }
    return root
}

@Suite("Ready, next and why not")
struct ReadinessTests {
    @Test("A step is ready when it isn't done and every dependency is")
    func readySteps() throws {
        let b = try board([step("A-1", status: "done"), step("A-2", deps: ["A-1"]), step("A-3", deps: ["A-2"]), step("A-4", status: "doing")])
        #expect(b.views.map(\.state) == [.done, .ready, .queued, .ready])
    }

    @Test("Next is the first ready step of the first active track, in file order")
    func nextStep() throws {
        #expect(try board([step("A-1", status: "done"), step("A-2"), step("A-3"), step("B-1")]).next == "A-2")
        #expect(try board([step("A-1", deps: ["A-2"]), step("A-2"), step("B-1")]).next == "A-2")
        // File order decides inside a track, track order between tracks.
        #expect(try board([step("B-1"), step("A-1")]).next == "A-1")
    }

    @Test("Next moves to the following active track when the first has nothing ready")
    func nextSkipsTracksWithNothingReady() throws {
        #expect(try board([step("A-1", status: "done"), step("A-2", deps: ["B-1"]), step("B-1")]).next == "B-1")
    }

    @Test("A parked track never gives the next step")
    func parkedIsNeverNext() throws {
        #expect(try board([step("A-1", status: "done"), step("P-1")]).next == nil)
    }

    @Test("The why-not sentence names the dependencies that aren't done")
    func whyNot() throws {
        let b = try board([
            step("A-1"), step("A-2", status: "done"), step("B-1"), step("B-2"),
            step("A-3", deps: ["A-1"]),
            step("A-4", deps: ["A-1", "A-2", "B-1"]),
            step("A-5", deps: ["A-1", "B-1", "B-2"]),
        ])
        #expect(b.whyNot("A-3") == "Comes after A-1, which isn't done.")
        #expect(b.whyNot("A-4") == "Comes after A-1 and B-1, which aren't done.")
        #expect(b.whyNot("A-5") == "Comes after A-1, B-1 and B-2, which aren't done.")
        #expect(b.whyNot("A-1") == nil)
        #expect(b.whyNot("A-2") == nil)
    }

    @Test("Needs you lists undone steps that need the maintainer, ready ones first")
    func needsYou() throws {
        let b = try board([
            step("A-1"),
            step("A-2", deps: ["A-1"], kind: "human"),
            step("A-3", status: "done", kind: "decision"),
            step("B-1", #","needs_you":"A second display""#),
            step("P-1", kind: "decision"),
        ])
        #expect(b.needsYou == ["B-1", "P-1", "A-2"])
        #expect(b.view("B-1")?.label == "waiting on you")
        #expect(b.view("P-1")?.label == "decision")
        #expect(b.view("A-2")?.label == "queued")
        #expect(b.view("A-1")?.label == "ready")
        #expect(b.view("A-3")?.label == "done")
    }
}

@Suite("Invalid plans stop the command")
struct InvalidPlanTests {
    static let cases: [(String, Data, String)] = [
        ("not JSON", Data("{ steps".utf8), "steps.json is not valid JSON"),
        ("a missing field", Data(#"{"tracks":[],"steps":[{"id":"A-1"}]}"#.utf8), "steps[0] has no \"track\""),
        ("an unknown dependency", planJSON([step("A-1"), step("A-2", deps: ["A-9"])]), "A-2 depends on A-9, which doesn't exist"),
        ("a duplicate id", planJSON([step("A-1"), step("A-1")]), "step id A-1 is used twice"),
        ("a cycle", planJSON([step("A-1", deps: ["A-2"]), step("A-2", deps: ["A-3"]), step("A-3", deps: ["A-1"])]), "cycle: A-1 → A-2 → A-3 → A-1"),
        ("a step that depends on itself", planJSON([step("A-1", deps: ["A-1"])]), "A-1 depends on itself"),
        ("an unknown track", planJSON([step("Z-1")]), "Z-1 is in track Z, which doesn't exist"),
        ("an unknown kind", planJSON([step("A-1", kind: "chore")]), "steps[0].kind"),
        ("an unknown status", planJSON([step("A-1", status: "finished")]), "steps[0].status"),
        ("a misspelled field", planJSON([step("A-1", #","need_you":"x""#)]), "A-1 has an unknown field \"need_you\""),
        ("an id outside its track", planJSON([step("A-one")]), "the id A-one is not A- and a number"),
        ("a path outside the repository", planJSON([step("A-1", #","prompt":"../x.md""#)]), "not a path inside this repository"),
    ]

    @Test("The message names the problem", arguments: cases.indices)
    func named(_ index: Int) {
        let (name, data, expected) = Self.cases[index]
        let message = problem { _ = try Plan.parse(data) }
        #expect(message.contains(expected), "\(name): \(message)")
    }

    @Test("No page is written", arguments: cases.indices)
    func noPage(_ index: Int) throws {
        let (name, data, _) = Self.cases[index]
        let root = try temporaryRoot(steps: data)
        defer { try? FileManager.default.removeItem(at: root) }
        let output = root.appendingPathComponent("board.html")
        let message = problem { _ = try Generator.run(root: root, output: output) { .skipped } }
        #expect(!message.isEmpty, "\(name) should stop the command")
        #expect(!FileManager.default.fileExists(atPath: output.path), "\(name) wrote a page")
    }

    @Test("A missing steps.json stops the command and writes no page")
    func missingFile() throws {
        let root = try temporaryRoot(steps: nil)
        defer { try? FileManager.default.removeItem(at: root) }
        let output = root.appendingPathComponent("board.html")
        let message = problem { _ = try Generator.run(root: root, output: output) { .skipped } }
        #expect(message.contains("docs/plan/steps.json not found"))
        #expect(!FileManager.default.fileExists(atPath: output.path))
    }

    @Test("A record that doesn't exist stops the command")
    func unknownRecords() {
        let decision = problem { _ = try board([step("A-1", #","refs":{"decision":"D99"}"#)], decisions: ["D1": "Open"]) }
        #expect(decision == "A-1 names D99, which isn't in the Register of docs/decisions.md")
        let proof = problem { _ = try board([step("A-1", #","refs":{"proof":"PROOF-099"}"#)]) }
        #expect(proof == "A-1 names PROOF-099, which isn't in the Register of docs/proofs.md")
        let issue = problem { _ = try board([step("A-1", #","refs":{"issue":7}"#)], issues: .read([1: "OPEN"])) }
        #expect(issue == "A-1 names issue #7, which GitHub doesn't list")
    }

    @Test("A named record whose file is missing stops the command and writes no page")
    func missingRegister() throws {
        let root = try temporaryRoot(steps: planJSON([step("A-1", #","refs":{"decision":"D1"}"#)]))
        defer { try? FileManager.default.removeItem(at: root) }
        let output = root.appendingPathComponent("board.html")
        let message = problem { _ = try Generator.run(root: root, output: output) { .skipped } }
        #expect(message.contains("docs/decisions.md not found"))
        #expect(!FileManager.default.fileExists(atPath: output.path))
    }
}

@Suite("Status comes from the record")
struct DerivedStatusTests {
    @Test("A closed issue makes a todo step done, and the disagreement is marked")
    func closedIssue() throws {
        let b = try board([step("A-1", #","refs":{"issue":5}"#), step("A-2", deps: ["A-1"])], issues: .read([5: "CLOSED"]))
        #expect(b.view("A-1")?.state == .done)
        #expect(b.view("A-1")?.disagrees == true)
        #expect(b.view("A-2")?.state == .ready)
        #expect(b.next == "A-2")
        let html = Page.render(b, generated: "now")
        #expect(html.contains("steps.json disagrees with the record for"))
        #expect(html.contains("steps.json says todo; the record says done. The record is shown."))
    }

    @Test("An open issue overrides a done in steps.json")
    func openIssue() throws {
        let b = try board([step("A-1", status: "done", #","refs":{"issue":5}"#)], issues: .read([5: "OPEN"]))
        #expect(b.view("A-1")?.state == .ready)
        #expect(b.view("A-1")?.disagrees == true)
    }

    @Test("The issue decides before the proof, and the proof before the decision")
    func precedence() throws {
        let both = try board(
            [step("A-1", #","refs":{"issue":5,"decision":"D1"}"#), step("A-2", #","refs":{"proof":"PROOF-001","decision":"D1"}"#)],
            decisions: ["D1": "Accepted"], proofs: ["PROOF-001": "Proposed"], issues: .read([5: "OPEN"]))
        #expect(both.view("A-1")?.done == false)
        #expect(both.view("A-1")?.readings.count == 2)
        #expect(both.view("A-2")?.done == false)
    }

    @Test("When GitHub can't be reached, steps.json is used and the page says so")
    func unreachable() throws {
        let b = try board(
            [step("A-1", status: "done", #","refs":{"issue":5,"decision":"D1"}"#)],
            decisions: ["D1": "Open"], issues: .unreachable("no network"))
        #expect(b.view("A-1")?.done == true)
        #expect(b.view("A-1")?.recordDecides == false)
        #expect(b.view("A-1")?.disagrees == false)
        let html = Page.render(b, generated: "now")
        #expect(html.contains("GitHub issues couldn't be read (no network)"))
        #expect(html.contains("issue #5 couldn't be read, so the status is the one in steps.json."))
    }

    @Test("Decision and proof statuses")
    func registers() throws {
        let b = try board(
            [
                step("A-1", #","refs":{"decision":"D1"}"#), step("A-2", status: "done", #","refs":{"decision":"D2"}"#),
                step("A-3", #","refs":{"decision":"D3"}"#), step("A-4", status: "done", #","refs":{"decision":"D3"}"#),
                step("A-5", #","refs":{"proof":"PROOF-001"}"#),
            ],
            decisions: ["D1": "Accepted 2026-11-14", "D2": "Open", "D3": "Revised"], proofs: ["PROOF-001": "Passed"])
        #expect(b.views.map(\.done) == [true, false, false, true, true])
        #expect(b.views.map(\.disagrees) == [true, true, false, false, true])
        // Revised doesn't say whether the step is done: steps.json is used, and the page says why.
        #expect(b.view("A-3")?.recordDecides == false)
        #expect(Page.render(b, generated: "now").contains("D3 in docs/decisions.md reads “Revised”, which doesn't say whether this step is done"))
    }

    @Test("Which statuses count as done")
    func verdicts() {
        #expect(Verdicts.decision("Accepted") == .done)
        #expect(Verdicts.decision("Accepted 2026-12-26") == .done)
        #expect(Verdicts.decision("Deferred 2026-11-09") == .done)
        #expect(Verdicts.decision("Open") == .notDone)
        #expect(Verdicts.decision("Pending proof") == .notDone)
        #expect(Verdicts.decision("Revised 2026-11-09 · pending proof") == .notDone)
        #expect(Verdicts.decision("Under development") == .notDone)
        #expect(Verdicts.decision("Revised") == .unclear)
        #expect(Verdicts.decision("Revised 2026-11-09") == .unclear)
        #expect(Verdicts.decision("Superseded") == .unclear)
        #expect(Verdicts.proof("Passed") == .done)
        #expect(Verdicts.proof("Proposed") == .notDone)
        #expect(Verdicts.proof("Deferred (D41: v1 history isn't migrated)") == .notDone)
        #expect(Verdicts.proof("Stale") == .notDone)
        #expect(Verdicts.proof("Sort of") == .unclear)
        #expect(Verdicts.issue("CLOSED") == .done)
        #expect(Verdicts.issue("OPEN") == .notDone)
    }
}

@Suite("The repository's own records")
struct RealRecordTests {
    func read(_ path: String) throws -> String {
        try String(contentsOf: repositoryRoot.appendingPathComponent(path), encoding: .utf8)
    }

    @Test("Every decision in docs/decisions.md has a status the board understands")
    func decisions() throws {
        let register = try Register.parse(markdown: read("docs/decisions.md"), file: "docs/decisions.md", idPrefix: "D")
        #expect(register.statuses.count >= 44)
        for number in 1...44 { #expect(register.statuses["D\(number)"] != nil, "D\(number) is missing") }
        let known = ["Accepted", "Revised", "Pending proof", "Open", "Deferred", "Under development", "Rejected"]
        for (id, status) in register.statuses {
            #expect(known.contains { status.hasPrefix($0) }, "\(id) has the status \(status)")
        }
        // D6 (polling changeCount) is accepted, with no date and nothing after it.
        #expect(register.statuses["D6"] == "Accepted")
        #expect(Verdicts.decision(try #require(register.statuses["D6"])) == .done)
    }

    @Test("Every proof in docs/proofs.md has a status the board understands")
    func proofs() throws {
        let register = try Register.parse(markdown: read("docs/proofs.md"), file: "docs/proofs.md", idPrefix: "PROOF-")
        for number in 1...17 {
            let id = "PROOF-" + String(repeating: "0", count: 3 - String(number).count) + String(number)
            let status = try #require(register.statuses[id], "\(id) is missing")
            #expect(Verdicts.proof(status) != .unclear, "\(id) has the status \(status)")
        }
    }

    @Test("The page is written from docs/plan/steps.json as it stands")
    func realPlan() throws {
        let output = FileManager.default.temporaryDirectory.appendingPathComponent("muninn-board-\(UUID().uuidString).html")
        defer { try? FileManager.default.removeItem(at: output) }
        let summary = try Generator.run(root: repositoryRoot, output: output) { .skipped }
        let html = try String(contentsOf: output, encoding: .utf8)
        #expect(!summary.board.views.isEmpty)
        for view in summary.board.views {
            #expect(html.contains("id=\"d-\(view.step.id)\""), "\(view.step.id) can't be selected")
            if view.state == .queued { #expect(summary.board.whyNot(view.step.id) != nil) }
            // Every record a step names was found and read (issues aside: GitHub isn't asked here).
            for reading in view.readings where reading.source != .issue(view.step.refs?.issue ?? -1) {
                #expect(reading.text != nil)
            }
        }
        expectSelfContained(html)
    }
}

/// Nothing in the page makes the browser ask for anything else.
func expectSelfContained(_ html: String) {
    for needle in ["<script src", "<link", "<img", "<iframe", "src=\"", "url(", "@import", "href=\"http", "href=\"//", "href=\"/"] {
        #expect(!html.contains(needle), "the page contains \(needle)")
    }
}

@Suite("The page")
struct PageTests {
    func page(_ steps: [String], files: [String: String] = [:]) throws -> String {
        Page.render(try board(steps, files: files), generated: "2026-12-26 18:00")
    }

    /// The text between two markers, to look at one part of the page.
    func part(_ html: String, from: String, to: String) -> String {
        guard let start = html.range(of: from), let end = html.range(of: to, range: start.upperBound..<html.endIndex) else { return "" }
        return String(html[start.lowerBound..<end.lowerBound])
    }

    @Test("It opens on Next, with the title, what it gives and the line that starts it")
    func nextWithPrompt() throws {
        let html = try page(
            [step("A-1", #","goal":"docs/plan/steps/A-1-goal.txt","prompt":"docs/plan/steps/A-1-prompt.md""#), step("A-2")],
            files: ["docs/plan/steps/A-1-goal.txt": "Done when A.", "docs/plan/steps/A-1-prompt.md": "Build it."])
        let next = part(html, from: "<section class=\"next\">", to: "</section>")
        #expect(next.contains("Title A-1"))
        #expect(next.contains("Gives A-1"))
        #expect(next.contains("Read docs/plan/steps/A-1-prompt.md and do it; the goal is docs/plan/steps/A-1-goal.txt."))
        // Next comes before the other sections.
        let order = ["class=\"next\"", "class=\"needs\"", "class=\"tracks\""].compactMap { html.range(of: $0)?.lowerBound }
        #expect(order.count == 3 && order == order.sorted())
    }

    @Test("It says so when the next step has no prompt file, or names one that doesn't exist")
    func nextWithoutPrompt() throws {
        let none = part(try page([step("A-1")]), from: "<section class=\"next\">", to: "</section>")
        #expect(none.contains("No prompt file has been written for this step yet"))
        #expect(!none.contains("and do it"))
        let missing = part(try page([step("A-1", #","prompt":"docs/plan/steps/A-1-prompt.md""#)]), from: "<section class=\"next\">", to: "</section>")
        #expect(missing.contains("steps.json names the prompt docs/plan/steps/A-1-prompt.md, but that file doesn't exist."))
    }

    @Test("It says so when nothing is ready")
    func nothingReady() throws {
        #expect(try page([step("A-1", status: "done")]).contains("Nothing is ready"))
    }

    @Test("Needs you shows what is needed, ready steps first")
    func needsYou() throws {
        let html = try page([
            step("A-1"), step("A-2", deps: ["A-1"], kind: "human", #","needs_you":"Log out and back in""#),
            step("B-1", kind: "decision", #","needs_you":"Pick a Team ID""#),
        ])
        let needs = part(html, from: "<section class=\"needs\">", to: "</section>")
        let first = try #require(needs.range(of: "Pick a Team ID"))
        let second = try #require(needs.range(of: "Log out and back in"))
        #expect(first.lowerBound < second.lowerBound)
        #expect(needs.contains("Needs you <span class=\"count\">2</span>"))
    }

    @Test("Active tracks show every step and a count; parked tracks are one line that opens")
    func tracks() throws {
        let html = try page([step("A-1", status: "done"), step("A-2", deps: ["A-1"]), step("A-3", deps: ["A-2"]), step("P-1"), step("P-2", deps: ["P-1"])])
        let tracks = part(html, from: "<section class=\"tracks\">", to: "</section>")
        #expect(tracks.contains("<h3>Alpha <span class=\"count\">1 of 3 done</span></h3>"))
        #expect(tracks.contains("<summary>Later <span class=\"count\">parked · 0 of 2 done · 1 ready · 1 queued</span></summary>"))
        for id in ["A-1", "A-2", "A-3", "P-1", "P-2"] { #expect(tracks.contains("href=\"#d-\(id)\"")) }
        #expect(tracks.contains("<span class=\"badge b-done\">done</span>"))
        #expect(tracks.contains("<span class=\"badge b-ready\">ready</span>"))
        #expect(tracks.contains("<span class=\"badge b-queued\">queued</span>"))
        #expect(tracks.contains("<p class=\"why\">Comes after A-2, which isn&#39;t done.</p>") || tracks.contains("<p class=\"why\">Comes after A-2, which isn't done.</p>"))
    }

    @Test("Selecting a step shows what it comes after, what waits on it, its note, records, goal and prompt")
    func detail() throws {
        let b = try board(
            [
                step("A-1"),
                step("A-2", deps: ["A-1"], #","note":"Mind the gap","refs":{"decision":"D7","proof":"PROOF-002"},"evidence":"docs/evidence/x/","goal":"g.txt","prompt":"p.md""#),
                step("A-3", deps: ["A-2"]),
            ],
            decisions: ["D7": "Open"], proofs: ["PROOF-002": "Running"], files: ["g.txt": "GOAL TEXT", "p.md": "PROMPT TEXT"])
        let html = Page.render(b, generated: "now")
        let detail = part(html, from: "id=\"d-A-2\"", to: "</section>")
        #expect(detail.contains("<h3>Comes after</h3>") && detail.contains("href=\"#d-A-1\""))
        #expect(detail.contains("<h3>Waiting on it</h3>") && detail.contains("href=\"#d-A-3\""))
        #expect(detail.contains("Mind the gap"))
        #expect(detail.contains("Decision D7, docs/decisions.md") && detail.contains("Proof PROOF-002, docs/proofs.md"))
        #expect(detail.contains("PROOF-002 in docs/proofs.md: Running") && detail.contains("D7 in docs/decisions.md: Open"))
        #expect(detail.contains("The status comes from PROOF-002 in docs/proofs.md."))
        #expect(detail.contains("Evidence: docs/evidence/x/") && detail.contains("(not found)"))
        #expect(detail.contains("GOAL TEXT") && detail.contains("PROMPT TEXT"))
        // A step with no goal or prompt file shows neither heading.
        let plain = part(html, from: "id=\"d-A-3\"", to: "</section>")
        #expect(!plain.contains("<h3>Goal") && !plain.contains("<h3>Prompt"))
    }

    @Test("Text from the plan is escaped, and the page asks for nothing else")
    func selfContained() throws {
        let html = try page([step("A-1", #","note":"<script src=\"https://example.com/x.js\"></script>""#)])
        #expect(html.contains("&lt;script src=&quot;https://example.com/x.js&quot;&gt;"))
        expectSelfContained(html)
    }
}

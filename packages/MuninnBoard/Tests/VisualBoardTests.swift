import Testing
import Foundation
import MuninnBoard

// PL-5: what the visual board adds to the model and the page. Helpers are in BoardTests.swift.

func count(_ needle: String, in text: String) -> Int {
    text.components(separatedBy: needle).count - 1
}

@Suite("Steps waiting on a step")
struct WaitingTests {
    @Test("The count follows the whole chain behind a step and leaves out done steps")
    func waiting() throws {
        let b = try board([
            step("A-1"), step("A-2", deps: ["A-1"]), step("A-3", deps: ["A-2"]),
            step("B-1", deps: ["A-1"], status: "done"), step("B-2", deps: ["A-3", "A-1"]), step("B-3"),
        ])
        #expect(b.view("A-1")?.waiting == 3) // A-2, A-3, B-2; B-1 is done
        #expect(b.view("A-2")?.waiting == 2) // A-3, B-2
        #expect(b.view("A-3")?.waiting == 1)
        #expect(b.view("B-2")?.waiting == 0)
        #expect(b.view("B-3")?.waiting == 0)
    }

    @Test("Needs you is split into blocking now and later, each with the most waited-on first")
    func twoLists() throws {
        let b = try board([
            step("A-1", kind: "human"),
            step("A-2", kind: "decision"), step("A-3", deps: ["A-2"]), step("A-4", deps: ["A-3"]),
            step("A-5", deps: ["A-1"], #","needs_you":"Say which""#),
            step("B-1", #","needs_you":"A second display","extra_mile":true"#),
            step("P-1", kind: "human"),
            step("P-2", kind: "decision"), step("P-3", deps: ["P-2"]),
        ])
        // Active tracks, no extra mile: A-2 (2 waiting), A-1 (1), A-5 (0, and queued).
        #expect(b.blockingNow == ["A-2", "A-1", "A-5"])
        // Parked tracks and extra miles: P-2 (1 waiting), then B-1 and P-1 (0) in track order.
        #expect(b.later == ["P-2", "B-1", "P-1"])
        #expect(Set(b.blockingNow + b.later) == Set(b.needsYou))

        let html = Page.render(b, generated: "now")
        #expect(html.contains("<h3>Blocking now <span class=\"count\">3</span></h3>"))
        #expect(html.contains("<h3>Later <span class=\"count\">3</span></h3>"))
        let blocking = try #require(html.range(of: "<h3>Blocking now"))
        let later = try #require(html.range(of: "<h3>Later"))
        let first = String(html[blocking.lowerBound..<later.lowerBound])
        let order = ["data-id=\"A-2\"", "data-id=\"A-1\"", "data-id=\"A-5\""].compactMap { first.range(of: $0)?.lowerBound }
        #expect(order.count == 3 && order == order.sorted())
        // The number is drawn: one tick per waiting step.
        #expect(first.contains("title=\"2 steps wait on it\"") && first.contains("<b>2</b>"))
        #expect(first.contains("<i></i><i></i></span>"))
        #expect(first.contains("title=\"1 step waits on it\""))
    }
}

@Suite("What the copy buttons copy")
struct CopyTests {
    func lines(_ extra: String = "", status: String = "todo", files: [String: String] = [:]) throws -> CopyLines {
        let b = try board([step("A-1", status: status, extra)], files: files)
        return CopyLines(try #require(b.view("A-1")))
    }

    @Test("With a goal and a prompt: the start line, the /goal command and the prompt")
    func written() throws {
        let c = try lines(#","goal":"docs/plan/steps/A-1-goal.txt","prompt":"docs/plan/steps/A-1-prompt.md""#,
                          files: ["docs/plan/steps/A-1-goal.txt": "Done when A holds.\n", "docs/plan/steps/A-1-prompt.md": "# A-1\nBuild it.\n"])
        #expect(c.start == "Read docs/plan/steps/A-1-prompt.md and do it; the goal is docs/plan/steps/A-1-goal.txt.")
        #expect(c.goal == "/goal Done when A holds.")
        #expect(c.prompt == "# A-1\nBuild it.\n")
        #expect(c.id == "A-1")
        #expect(!c.startIsRequest && !c.goalIsRequest && !c.promptIsRequest)
    }

    @Test("With neither: every line asks for them to be written, and never starts the step")
    func neither() throws {
        let c = try lines()
        let request = "Write the goal and the prompt for A-1 (Title A-1), as docs/plan/steps/A-1-goal.txt and docs/plan/steps/A-1-prompt.md, the way docs/plan/README.md describes, and add both paths to docs/plan/steps.json. Don't start the step."
        #expect(c.start == request && c.goal == request && c.prompt == request)
        #expect(c.startIsRequest && c.goalIsRequest && c.promptIsRequest)
    }

    @Test("With only a prompt: the start line has no goal, and the goal is asked for")
    func promptOnly() throws {
        let c = try lines(#","prompt":"p.md""#, files: ["p.md": "Build it."])
        #expect(c.start == "Read p.md and do it.")
        #expect(c.goal == "Write the goal for A-1 (Title A-1), as docs/plan/steps/A-1-goal.txt, the way docs/plan/README.md describes, and add its path to docs/plan/steps.json. Don't start the step.")
        #expect(!c.startIsRequest && c.goalIsRequest)
    }

    @Test("A named file that doesn't exist is asked for by its own name")
    func namedButMissing() throws {
        let c = try lines(#","goal":"g.txt","prompt":"docs/plan/custom-prompt.md""#, files: ["g.txt": "Goal."])
        #expect(c.start == "Write the prompt for A-1 (Title A-1), as docs/plan/custom-prompt.md, the way docs/plan/README.md describes, and add its path to docs/plan/steps.json. Don't start the step.")
        #expect(c.goal == "/goal Goal.")
    }

    @Test("The page's buttons carry those lines, the id and the evidence path")
    func buttons() throws {
        let b = try board(
            [step("A-1", #","goal":"g.txt","prompt":"p.md""#), step("A-2"), step("A-3", status: "done", #","evidence":"docs/evidence/x/""#)],
            files: ["g.txt": "Goal \"one\"\nand two", "p.md": "Prompt <text>"])
        let html = Page.render(b, generated: "now")
        func detail(_ id: String) -> String {
            guard let start = html.range(of: "id=\"d-\(id)\""), let end = html.range(of: "</section>", range: start.upperBound..<html.endIndex) else { return "" }
            return String(html[start.lowerBound..<end.lowerBound])
        }
        let one = detail("A-1")
        #expect(one.contains("data-kind=\"start\" data-what=\"the start line for A-1\" data-copy=\"Read p.md and do it; the goal is g.txt.\">Copy start line</button>"))
        #expect(one.contains("data-kind=\"goal\" data-what=\"the /goal command for A-1\" data-copy=\"/goal Goal &quot;one&quot;&#10;and two\">Copy /goal command</button>"))
        #expect(one.contains("data-kind=\"prompt\" data-what=\"the prompt of A-1\" data-copy=\"Prompt &lt;text&gt;\">Copy prompt</button>"))
        #expect(one.contains("data-kind=\"id\" data-what=\"the id A-1\" data-copy=\"A-1\">Copy id</button>"))
        let two = detail("A-2")
        #expect(two.contains("data-kind=\"start\" data-request=\"1\""))
        #expect(two.contains("data-copy=\"Write the goal and the prompt for A-2 (Title A-2), as docs/plan/steps/A-2-goal.txt and docs/plan/steps/A-2-prompt.md,"))
        #expect(two.contains(">Copy a request to write its goal and prompt</button>"))
        // A done step has nothing to start: its id and its evidence path.
        let three = detail("A-3")
        #expect(!three.contains("data-kind=\"start\""))
        #expect(three.contains("data-kind=\"evidence\" data-what=\"the evidence path of A-3\" data-copy=\"docs/evidence/x/\">Copy evidence path</button>"))
        // The Next card has the buttons too.
        let next = try #require(html.range(of: "<section class=\"next\">"))
        let card = String(html[next.lowerBound..<(html.range(of: "</section>", range: next.upperBound..<html.endIndex)?.lowerBound ?? html.endIndex)])
        #expect(card.contains("Copy start line") && card.contains("Copy /goal command") && card.contains("Copy id"))
    }
}

@Suite("The map")
struct MapTests {
    let steps = [
        step("A-1"), step("A-2", deps: ["A-1"]), step("A-3", deps: ["A-1"]), step("A-4"),
        step("B-1", deps: ["A-2"]), step("B-2", deps: ["B-1", "P-1"]),
        step("P-1"),
    ]

    @Test("A lane per track in track order, and every step to the right of what it comes after")
    func lanes() throws {
        let plan = try Plan.parse(planJSON(steps))
        let map = MapLayout(plan: plan)
        #expect(map.lanes == ["A", "B", "P"])
        #expect(map.nodes.map(\.id) == plan.steps.map(\.id))
        for node in map.nodes {
            #expect(map.lanes[node.lane] == plan.steps.first { $0.id == node.id }?.track)
        }
        // No two steps of a lane share a column.
        for lane in map.lanes.indices {
            let columns = map.nodes.filter { $0.lane == lane }.map(\.column)
            #expect(Set(columns).count == columns.count)
        }
        for line in map.lines {
            let from = try #require(map.node(line.from)), to = try #require(map.node(line.to))
            #expect(from.column < to.column, "\(line.from) should be left of \(line.to)")
        }
        #expect(map.columns == (map.nodes.map(\.column).max() ?? 0) + 1)
        // A step nothing waits on (A-4) sits before the one the others come after (A-1).
        #expect(try #require(map.node("A-4")).column < (try #require(map.node("A-1"))).column)
    }

    @Test("One line per dependency: straight to the next column, over the steps between, or across lanes")
    func lines() throws {
        let map = MapLayout(plan: try Plan.parse(planJSON(steps)))
        #expect(map.lines.count == 5)
        func route(_ from: String, _ to: String) -> MapLayout.Route? { map.lines.first { $0.from == from && $0.to == to }?.route }
        // A-3, which nothing waits on, takes the column next to A-1; A-2 goes over it.
        #expect(route("A-1", "A-3") == .straight)
        #expect(route("A-1", "A-2") == .over)
        #expect(route("A-2", "B-1") == .across)
        #expect(route("B-1", "B-2") == .straight)
        #expect(route("P-1", "B-2") == .across)
    }

    @Test("The page draws it as inline SVG: a mark per step, a line per dependency in both looks, and one eye")
    func drawn() throws {
        let b = try board(steps)
        let html = Page.render(b, generated: "now")
        let start = try #require(html.range(of: "<svg class=\"plan\""))
        let end = try #require(html.range(of: "</svg>", range: start.upperBound..<html.endIndex))
        let svg = String(html[start.lowerBound..<end.lowerBound])
        #expect(count("<a class=\"node ", in: svg) == 7)
        #expect(count("<path class=\"edge ", in: svg) == 5)
        #expect(count(" data-forge=\"M", in: svg) == 5 && count(" data-aether=\"M", in: svg) == 5)
        #expect(count("<rect class=\"lane-bg\"", in: svg) == 3)
        #expect(svg.contains("<g class=\"lane parked\" data-track=\"P\">"))
        #expect(svg.contains(">0/4</text>"))
        // Next is by file order, not by place on the map: A-1, though A-4 is drawn to its left.
        #expect(b.next == "A-1")
        #expect(count("is-next", in: svg) == 1 && count("eye-pupil", in: svg) == 1)
        #expect(svg.contains("id=\"n-A-1\" href=\"#d-A-1\""))
        #expect(svg.contains("data-deps=\"B-1 P-1\""))
        // A line from a step that isn't done is drawn solid; from a done one, dotted.
        #expect(count("edge e-open", in: svg) == 5)
    }

    @Test("Each state has its own shape, shown in the legend, with an extra mile and the next step marked on top")
    func shapes() throws {
        let html = Page.render(try board([
            step("A-1", status: "done"), step("A-2"), step("A-3", deps: ["A-2"]),
            step("A-4", kind: "human"), step("A-5", kind: "decision"), step("A-6", #","extra_mile":true"#),
        ]), generated: "now")
        let start = try #require(html.range(of: "<svg class=\"plan\""))
        let svg = String(html[start.lowerBound..<(html.range(of: "</svg>", range: start.upperBound..<html.endIndex)?.lowerBound ?? html.endIndex)])
        #expect(count("class=\"m m-done\"", in: svg) == 1 && svg.contains("class=\"m-cut\""))
        #expect(count("class=\"m m-ready\"", in: svg) == 2)
        #expect(count("class=\"m m-queued\"", in: svg) == 1)
        #expect(count("class=\"m m-you\"", in: svg) == 1)
        #expect(count("class=\"m m-decision\"", in: svg) == 1)
        #expect(count("class=\"m-extra\"", in: svg) == 1)
        #expect(count("class=\"eye-lid\"", in: svg) == 1)
        let tools = try #require(html.range(of: "<div class=\"tools\""))
        let legend = String(html[tools.lowerBound..<(html.range(of: "</div>", range: tools.upperBound..<html.endIndex)?.lowerBound ?? html.endIndex)])
        for state in ["done", "ready", "queued", "waiting on you", "decision"] {
            #expect(legend.contains("data-state=\"\(state)\""))
        }
        #expect(legend.contains("m-extra") && legend.contains("eye-lid"))
    }
}

@Suite("What is built, and the page's controls")
struct BuiltTests {
    @Test("A done step shows when it was done, from its evidence or its record, or says nothing records it")
    func doneOn() throws {
        let b = try Board.build(
            plan: Plan.parse(planJSON([
                step("A-1", status: "done", #","evidence":"docs/evidence/plan/2026-12-26/""#),
                step("A-2", status: "done", #","evidence":"docs/evidence/gate/""#),
                step("A-3", #","refs":{"decision":"D1"}"#),
                step("A-4", status: "done"),
                step("A-5"),
            ])),
            decisions: Register(file: "docs/decisions.md", statuses: ["D1": "Accepted 2026-11-14"]),
            files: ["docs/evidence/plan/2026-12-26/": "", "docs/evidence/gate/": ""],
            evidenceDates: ["docs/evidence/gate/": "2026-12-24"])
        #expect(b.views.map(\.doneOn) == ["2026-12-26", "2026-12-24", "2026-11-14", nil, nil])
        let html = Page.render(b, generated: "now", rootHref: "../../")
        #expect(html.contains("<p class=\"done-on\">Done, recorded 2026-12-26.</p>"))
        #expect(html.contains("<p class=\"done-on\">Done. No record says when.</p>"))
        #expect(html.contains("Evidence: <a class=\"out\" href=\"../../docs/evidence/plan/2026-12-26/\">docs/evidence/plan/2026-12-26/</a>"))
        // The header: a figure and a drawing with a bar per step.
        #expect(html.contains("<div class=\"progress\"><b>4</b><span>of 5 steps done</span><svg class=\"strip\""))
        let strip = try #require(html.range(of: "<svg class=\"strip\""))
        let drawing = String(html[strip.lowerBound..<(html.range(of: "</svg>", range: strip.upperBound..<html.endIndex)?.lowerBound ?? html.endIndex)])
        #expect(count("class=\"sd\"", in: drawing) == 4 && count("class=\"st0\"", in: drawing) == 1)
        expectSelfContained(html)
    }

    @Test("Without a way to the repository, evidence is shown as a path and not linked")
    func noLinkOutsideTheCheckout() throws {
        let html = Page.render(try board([step("A-1", status: "done", #","evidence":"docs/evidence/x/""#)], files: ["docs/evidence/x/": ""]), generated: "now")
        #expect(html.contains("<li>Evidence: docs/evidence/x/</li>"))
    }

    @Test("Two looks, the filters, the keys and reduced motion are in the page, with one inline script and nothing fetched")
    func controls() throws {
        let html = Page.render(try board([step("A-1"), step("B-1", #","extra_mile":true"#)]), generated: "now")
        #expect(html.contains("<html lang=\"en\" data-look=\"forge\">"))
        #expect(html.contains("data-look=\"forge\" aria-pressed=\"true\">Forge</button>") && html.contains("data-look=\"aether\" aria-pressed=\"false\">Aether</button>"))
        #expect(html.contains("html[data-look=forge]{") && html.contains("html[data-look=aether]{"))
        #expect(html.contains("localStorage.setItem('muninn-board-look'"))
        for control in ["id=\"q\"", "data-toggle=\"needs\"", "data-toggle=\"extra\"", "data-track=\"A\" aria-pressed", "id=\"clear\"", "No step matches these filters.", "id=\"keys\"", "id=\"toast\""] {
            #expect(html.contains(control), "missing \(control)")
        }
        #expect(html.contains("@media (prefers-reduced-motion:reduce)") && html.contains("still.matches"))
        // What the filters read from each step.
        #expect(html.contains("data-id=\"B-1\" data-track=\"B\" data-state=\"ready\" data-needs=\"0\" data-extra=\"1\" data-text=\"b-1 title b-1 gives b-1"))
        #expect(count("<script", in: html) == 2 && count("</script>", in: html) == 2)
        expectSelfContained(html)
        // Only the palette of docs/brand.md: every colour in the stylesheet is one of its six, or bone or ink with alpha.
        let allowed = ["#171716", "#232321", "#373735", "#E9E4D8", "#D93D22", "#D9922D"]
        let style = String(html[(try #require(html.range(of: "<style>"))).upperBound..<(try #require(html.range(of: "</style>"))).lowerBound])
        var rest = Substring(style)
        while let hash = rest.range(of: "#") {
            let hex = rest[hash.lowerBound...].prefix(7)
            if hex.dropFirst().allSatisfy(\.isHexDigit), hex.count == 7 { #expect(allowed.contains(String(hex)), "\(hex) is not a brand colour") }
            rest = rest[hash.upperBound...]
        }
        for rgba in style.components(separatedBy: "rgba(").dropFirst() {
            #expect(["233,228,216,", "35,35,33,", "23,23,22,", "217,61,34,"].contains { rgba.hasPrefix($0) }, "rgba(\(rgba.prefix(16)) is not a brand colour")
        }
    }
}

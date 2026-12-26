import Foundation

/// The board as one self-contained HTML page: inline CSS, inline SVG and one inline script.
/// Nothing is loaded from anywhere else, so it opens from disk with the network off.
/// Every state shown comes from Board; the script only selects, filters, copies and restyles.
public enum Page {
    /// rootHref is the way from the page's folder to the repository root ("../../"), used to
    /// link evidence. Nil when the page is written outside the checkout: no links are made.
    public static func render(_ board: Board, generated: String, rootHref: String? = nil) -> String {
        let layout = MapLayout(plan: board.plan)
        var html = "<!doctype html>\n<html lang=\"en\" data-look=\"forge\">\n<head>\n<meta charset=\"utf-8\">\n"
        html += "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">\n"
        html += "<title>Muninn — Plan</title>\n<style>\n\(css)</style>\n<script>\n\(earlyScript)</script>\n</head>\n"
        html += "<body data-next=\"\(attr(board.next ?? ""))\">\n"
        html += header(board, generated)
        html += "<div class=\"app\">\n<div class=\"rail\">\n"
        html += next(board, rootHref)
        html += needsYou(board)
        html += "</div>\n<div class=\"main\">\n"
        html += tracks(board, layout)
        html += "<aside class=\"pane\">\n"
        for view in board.views { html += detail(view, board, rootHref) }
        html += "</aside>\n</div>\n</div>\n"
        html += keys
        html += "<div id=\"toast\" role=\"status\" aria-live=\"polite\"></div>\n"
        html += "<script>\n\(script)</script>\n</body>\n</html>\n"
        return html
    }

    static func esc(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    /// For attribute values: line breaks survive as character references.
    static func attr(_ text: String) -> String {
        esc(text).replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "&#10;")
    }

    // MARK: Marks

    /// The mark of a state, drawn around 0,0. Shape and colour both change with the state:
    /// done is a filled disc with a tick cut in it, ready a heavy ring, queued a small dashed
    /// ring, waiting on you a filled triangle, decision a diamond. An extra mile adds a dotted
    /// ring, and the next step sits inside the eye.
    static func markShape(_ label: String, extra: Bool, next: Bool) -> String {
        var out = ""
        if next { out += "<path class=\"eye-lid\" d=\"M-24 0Q0 -21 24 0Q0 21 -24 0Z\"/>" }
        if extra { out += "<circle class=\"m-extra\" r=\"17\"/>" }
        switch label {
        case "done": out += "<circle class=\"m m-done\" r=\"10\"/><path class=\"m-cut\" d=\"M-4.6 0.4l3.2 3.4l6.2-7.4\"/>"
        case "ready": out += "<circle class=\"m m-ready\" r=\"10\"/>"
        case "queued": out += "<circle class=\"m m-queued\" r=\"6.5\"/>"
        case "decision": out += "<path class=\"m m-decision\" d=\"M0 -13L13 0L0 13L-13 0Z\"/>"
        default: out += "<path class=\"m m-you\" d=\"M0 -12L12 9H-12Z\"/>"
        }
        if next { out += "<circle class=\"eye-pupil\" r=\"4\"/>" }
        return out
    }

    private static func icon(_ label: String, extra: Bool = false, next: Bool = false) -> String {
        let box = next ? "-27 -20 54 40" : "-20 -20 40 40"
        return "<svg class=\"mk\(next ? " mk-eye" : "")\" viewBox=\"\(box)\" aria-hidden=\"true\">\(markShape(label, extra: extra, next: next))</svg>"
    }

    private static func icon(_ view: StepView, _ board: Board) -> String {
        icon(view.label, extra: view.step.extraMile == true, next: board.next == view.step.id)
    }

    // MARK: Shared pieces

    private static func link(_ id: String, _ board: Board, title: Bool = true, mark: Bool = false) -> String {
        let view = board.view(id)
        let name = view.map { title ? " " + esc($0.step.title) : "" } ?? ""
        let drawn = mark ? (view.map { icon($0, board) } ?? "") : ""
        return "<a href=\"#d-\(esc(id))\">\(drawn)<span class=\"id\">\(esc(id))</span>\(name)</a>"
    }

    /// What the script filters on. Every element that stands for a step carries these.
    private static func data(_ view: StepView) -> String {
        let step = view.step
        let text = [step.id, step.title, step.gives, step.note ?? "", step.needsYou ?? ""].joined(separator: " ").lowercased()
        return "data-id=\"\(attr(step.id))\" data-track=\"\(attr(step.track))\" data-state=\"\(view.label)\""
            + " data-needs=\"\(view.waitsOnYou ? 1 : 0)\" data-extra=\"\(step.extraMile == true ? 1 : 0)\" data-text=\"\(attr(text))\""
    }

    private static func badges(_ view: StepView) -> String {
        let kind: String
        switch view.label {
        case "done": kind = "b-done"
        case "ready": kind = "b-ready"
        case "queued": kind = "b-queued"
        default: kind = "b-you"
        }
        var out = "<span class=\"badge \(kind)\">\(view.label)</span>"
        if view.state == .ready, view.step.status == .doing { out += "<span class=\"badge b-tag\">in progress</span>" }
        if view.step.extraMile == true { out += "<span class=\"badge b-tag\">extra mile</span>" }
        if view.state == .queued, view.waitsOnYou {
            out += "<span class=\"badge b-tag\">\(view.step.kind == .decision ? "decision" : "needs you")</span>"
        }
        if view.disagrees { out += "<span class=\"badge b-diff\">differs from steps.json</span>" }
        if !view.recordDecides, let first = view.readings.first {
            out += "<span class=\"badge b-diff\">\(first.text == nil ? "record not read" : "record unclear")</span>"
        }
        return out
    }

    private static func needed(_ view: StepView) -> String {
        view.step.needsYou ?? "steps.json doesn't say what is needed; a \(view.step.kind.rawValue) step is the maintainer's."
    }

    private static func doneLine(_ view: StepView) -> String {
        view.doneOn.map { "Done, recorded \(esc($0))." } ?? "Done. No record says when."
    }

    private static func copyButton(_ kind: String, _ text: String, what: String, label: String, request: Bool = false) -> String {
        "<button type=\"button\" class=\"copy\" data-kind=\"\(kind)\"\(request ? " data-request=\"1\"" : "") data-what=\"\(attr(what))\" data-copy=\"\(attr(text))\">\(esc(label))</button>"
    }

    /// The copy buttons of one step. A done step has nothing to start, so it gets its id,
    /// its evidence path, and its goal and prompt only when they exist.
    private static func buttons(_ view: StepView) -> String {
        let lines = CopyLines(view)
        let id = view.step.id
        var out = "<div class=\"copies\">"
        if !view.done {
            let both = lines.goalIsRequest && lines.promptIsRequest
            out += copyButton("start", lines.start,
                              what: lines.startIsRequest ? "a request to write the \(both ? "goal and prompt" : "prompt") of \(id)" : "the start line for \(id)",
                              label: lines.startIsRequest ? "Copy a request to write its \(both ? "goal and prompt" : "prompt")" : "Copy start line",
                              request: lines.startIsRequest)
        }
        // A missing goal is asked for by its own button only when the prompt exists; otherwise the start button asks for both.
        if !lines.goalIsRequest || (!view.done && !lines.promptIsRequest) {
            out += copyButton("goal", lines.goal, what: lines.goalIsRequest ? "a request to write the goal of \(id)" : "the /goal command for \(id)",
                              label: lines.goalIsRequest ? "Copy a request to write its goal" : "Copy /goal command", request: lines.goalIsRequest)
        }
        if !lines.promptIsRequest {
            out += copyButton("prompt", lines.prompt, what: "the prompt of \(id)", label: "Copy prompt")
        }
        out += copyButton("id", lines.id, what: "the id \(id)", label: "Copy id")
        if let path = lines.evidence {
            out += copyButton("evidence", path, what: "the evidence path of \(id)", label: "Copy evidence path")
        }
        return out + "</div>\n"
    }

    // MARK: Header

    private static func header(_ board: Board, _ generated: String) -> String {
        let done = board.views.filter(\.done).count
        var out = "<header class=\"top\">\n<h1 class=\"brand\">Muninn <span>plan</span></h1>\n"
        out += "<div class=\"progress\"><b>\(done)</b><span>of \(board.views.count) steps done</span>\(strip(board))</div>\n"
        out += "<div class=\"meta\">\n<p>Written \(esc(generated)) from docs/plan/steps.json"
        if let updated = board.plan.updated { out += " (updated \(esc(updated)))" }
        out += ".</p>\n"
        let named = board.views.contains { $0.step.refs?.issue != nil }
        switch board.issues {
        case .read:
            out += "<p>GitHub issues were read.</p>\n"
        case .unreachable(let reason):
            out += "<p class=\"warn\">GitHub issues couldn't be read (\(esc(reason))). Steps that name an issue show the status in steps.json.</p>\n"
        case .skipped where named:
            out += "<p class=\"warn\">GitHub issues weren't read (--no-github). Steps that name an issue show the status in steps.json.</p>\n"
        case .skipped:
            break
        }
        let differing = board.views.filter(\.disagrees)
        if !differing.isEmpty {
            let ids = differing.map { link($0.step.id, board, title: false) }
            out += "<p class=\"warn\">steps.json disagrees with the record for \(Board.list(ids)). The record is shown.</p>\n"
        }
        out += "</div>\n"
        out += "<div class=\"looks\" role=\"group\" aria-label=\"Look\"><button type=\"button\" data-look=\"forge\" aria-pressed=\"true\">Forge</button>"
        out += "<button type=\"button\" data-look=\"aether\" aria-pressed=\"false\">Aether</button></div>\n"
        out += "<button type=\"button\" id=\"keysbtn\">Keys <kbd>?</kbd></button>\n"
        return out + "</header>\n"
    }

    /// One bar per step, grouped by track: a done step is a full bar, any other a short open one.
    private static func strip(_ board: Board) -> String {
        var x = 0
        var bars = ""
        for track in board.plan.tracks {
            for view in board.views(in: track) {
                bars += view.done
                    ? "<rect class=\"sd\" x=\"\(x)\" y=\"0\" width=\"5\" height=\"16\"/>"
                    : "<rect class=\"st0\" x=\"\(x).5\" y=\"8.5\" width=\"4\" height=\"7\"/>"
                x += 7
            }
            x += 6
        }
        let done = board.views.filter(\.done).count
        return "<svg class=\"strip\" viewBox=\"0 0 \(max(x - 6, 1)) 16\" role=\"img\" aria-label=\"\(done) of \(board.views.count) steps done, by track\">\(bars)</svg>"
    }

    // MARK: Next

    private static func next(_ board: Board, _ rootHref: String?) -> String {
        var out = "<section class=\"next\">\n<p class=\"label\">\(icon("ready", next: true))Next</p>\n"
        guard let id = board.next, let view = board.view(id) else {
            out += "<h2>Nothing is ready</h2>\n<p class=\"gives\">No active track has a step whose dependencies are all done.</p>\n</section>\n"
            return out
        }
        out += "<h2>\(link(id, board))</h2>\n"
        out += "<p class=\"crumb\">\(esc(view.track.name)), \(view.step.kind.rawValue) \(badges(view))</p>\n"
        out += "<p class=\"gives\">\(esc(view.step.gives))</p>\n"
        if view.waitsOnYou { out += "<p class=\"you\">Needs you: \(esc(needed(view)))</p>\n" }
        if view.waiting > 0 { out += "<p class=\"crumb\">\(view.waiting) \(view.waiting == 1 ? "step waits" : "steps wait") on it.</p>\n" }
        out += start(view)
        out += buttons(view)
        return out + "</section>\n"
    }

    /// The line that starts a step (docs/plan/README.md), or a plain statement that it can't be given yet.
    private static func start(_ view: StepView) -> String {
        var out = "<div class=\"start\">\n"
        switch view.prompt {
        case .none:
            out += "<p>No prompt file has been written for this step yet, so there is no line to start it with.</p>\n"
        case .missing(let path):
            out += "<p class=\"warn\">steps.json names the prompt \(esc(path)), but that file doesn't exist.</p>\n"
        case .present(let prompt, _):
            switch view.goal {
            case .present(let goal, _):
                out += "<p>To start it in a new session:</p>\n<ol>\n"
                out += "<li>Set the goal: <code>/goal</code> followed by the text of <code>\(esc(goal))</code></li>\n"
                out += "<li>Then send: <code class=\"line\">Read \(esc(prompt)) and do it; the goal is \(esc(goal)).</code></li>\n</ol>\n"
            case .missing(let goal):
                out += "<p class=\"warn\">steps.json names the goal \(esc(goal)), but that file doesn't exist.</p>\n"
                out += "<p>To start it in a new session, send: <code class=\"line\">Read \(esc(prompt)) and do it.</code></p>\n"
            case .none:
                out += "<p>No goal file has been written for this step yet.</p>\n"
                out += "<p>To start it in a new session, send: <code class=\"line\">Read \(esc(prompt)) and do it.</code></p>\n"
            }
        }
        return out + "</div>\n"
    }

    // MARK: Needs you

    private static func needsYou(_ board: Board) -> String {
        var out = "<section class=\"needs\">\n<h2>Needs you <span class=\"count\">\(board.needsYou.count)</span></h2>\n"
        guard !board.needsYou.isEmpty else { return out + "<p class=\"gives\">Nothing waits on you.</p>\n</section>\n" }
        let most = max(1, board.views.map(\.waiting).max() ?? 1)
        func group(_ title: String, _ about: String, _ ids: [String]) -> String {
            var list = "<div class=\"fgroup\">\n<h3>\(title) <span class=\"count\">\(ids.count)</span></h3>\n<p class=\"sub\">\(about)</p>\n"
            guard !ids.isEmpty else { return list + "<p class=\"sub\">Nothing.</p>\n</div>\n" }
            list += "<ol>\n"
            for id in ids {
                guard let view = board.view(id) else { continue }
                let count = view.waiting
                let said = count == 1 ? "1 step waits on it" : "\(count) steps wait on it"
                list += "<li class=\"step st s-\(view.state.rawValue)\" \(data(view))>"
                list += "<span class=\"wait\(count == 0 ? " w0" : "")\" title=\"\(said)\" aria-label=\"\(said)\"><b>\(count)</b>"
                list += "<span class=\"ticks\" style=\"--of:\(most)\">\(String(repeating: "<i></i>", count: count))</span></span>"
                list += "<div class=\"body\">\(link(id, board, mark: true))\(badges(view))"
                if view.track.state == .parked { list += "<span class=\"badge b-tag\">parked track</span>" }
                list += "<p class=\"why\">\(esc(needed(view)))</p>"
                if let why = board.whyNot(id) { list += "<p class=\"why\">\(esc(why))</p>" }
                list += "</div></li>\n"
            }
            return list + "</ol>\n<p class=\"none\" hidden>Nothing here matches the filters.</p>\n</div>\n"
        }
        out += group("Blocking now", "In an active track. The number is how many steps wait on it; most first.", board.blockingNow)
        out += group("Later", "Parked tracks and extra miles.", board.later)
        return out + "</section>\n"
    }

    // MARK: The map and the track lists

    private static func tracks(_ board: Board, _ layout: MapLayout) -> String {
        var out = "<section class=\"tracks\">\n"
        out += tools(board)
        out += "<div class=\"map\">\n\(map(board, layout))<p class=\"empty\" hidden>No step matches these filters.</p>\n</div>\n"
        out += "<div class=\"lists\">\n<h2>Tracks</h2>\n"
        for track in board.plan.tracks {
            let views = board.views(in: track)
            let done = views.filter(\.done).count
            var rows = "<p class=\"gives\">\(esc(track.gives))</p>\n<ul>\n"
            for view in views {
                rows += "<li class=\"step st s-\(view.state.rawValue)\" \(data(view))>\(link(view.step.id, board, mark: true))\(badges(view))"
                if let why = board.whyNot(view.step.id) {
                    rows += "<p class=\"why\">\(esc(why))</p>"
                } else if view.waitsOnYou {
                    rows += "<p class=\"why\">Needs you: \(esc(needed(view)))</p>"
                } else if view.done {
                    rows += "<p class=\"why\">\(doneLine(view))</p>"
                }
                rows += "</li>\n"
            }
            rows += "</ul>\n<p class=\"none\" hidden>Nothing in this track matches the filters.</p>\n"
            switch track.state {
            case .active:
                out += "<article class=\"track fgroup\">\n<h3>\(esc(track.name)) <span class=\"count\">\(done) of \(views.count) done</span></h3>\n\(rows)</article>\n"
            case .parked:
                let ready = views.filter { $0.state == .ready }.count
                let queued = views.filter { $0.state == .queued }.count
                out += "<details class=\"track fgroup\">\n<summary>\(esc(track.name)) <span class=\"count\">parked · \(done) of \(views.count) done · \(ready) ready · \(queued) queued</span></summary>\n\(rows)</details>\n"
            }
        }
        return out + "</div>\n</section>\n"
    }

    /// The filters. The state buttons are also the legend: each shows the mark it filters by.
    private static func tools(_ board: Board) -> String {
        var out = "<div class=\"tools\" role=\"group\" aria-label=\"Filters\">\n"
        out += "<input id=\"q\" type=\"search\" placeholder=\"Filter by text\" aria-label=\"Filter steps by text\" autocomplete=\"off\">\n<span class=\"fset\">"
        for label in ["done", "ready", "queued", "waiting on you", "decision"] {
            out += "<button type=\"button\" class=\"f\" data-state=\"\(label)\" aria-pressed=\"false\">\(icon(label))\(label)</button>"
        }
        out += "</span>\n<span class=\"fset\">"
        for track in board.plan.tracks {
            out += "<button type=\"button\" class=\"f\" data-track=\"\(attr(track.id))\" aria-pressed=\"false\" title=\"\(attr(track.name))\">\(esc(track.id))</button>"
        }
        out += "</span>\n<span class=\"fset\">"
        out += "<button type=\"button\" class=\"f\" data-toggle=\"needs\" aria-pressed=\"false\">Needs you only</button>"
        out += "<button type=\"button\" class=\"f\" data-toggle=\"extra\" aria-pressed=\"false\">\(icon("queued", extra: true))Hide extra miles</button>"
        if let id = board.next {
            out += "<a class=\"f f-next\" href=\"#d-\(attr(id))\">\(icon("ready", next: true))Next</a>"
        }
        out += "</span>\n<output id=\"shown\">\(board.views.count) of \(board.views.count) steps</output>\n"
        out += "<button type=\"button\" id=\"clear\" hidden>Clear filters</button>\n"
        return out + "</div>\n"
    }

    // Map geometry, in the SVG's own units.
    private static let labelWidth = 196
    private static let columnWidth = 80
    private static let laneHeight = 78
    private static let radius = 13

    private static func x(_ column: Int) -> Int { labelWidth + columnWidth * column + columnWidth / 2 }
    private static func y(_ lane: Int) -> Int { 4 + laneHeight * lane + laneHeight / 2 }

    /// Forge draws lines square: along gutters between columns and along lane edges, never through a mark.
    static func forgePath(_ line: MapLayout.Line, _ layout: MapLayout) -> String {
        guard let a = layout.node(line.from), let b = layout.node(line.to) else { return "" }
        let (x1, y1, x2, y2) = (x(a.column), y(a.lane), x(b.column), y(b.lane))
        switch line.route {
        case .straight:
            return "M\(x1 + radius) \(y1)H\(x2 - radius)"
        case .over:
            let rise = 22 + 4 * ((b.column - a.column) % 4)
            return "M\(x1) \(y1 - radius)V\(y1 - rise)H\(x2)V\(y2 - radius)"
        case .across:
            let leave = x1 + columnWidth / 2
            let arrive = x2 - columnWidth / 2
            if leave == arrive { return "M\(x1 + radius) \(y1)H\(leave)V\(y2)H\(x2 - radius)" }
            let edge = y2 > y1 ? y2 - laneHeight / 2 : y2 + laneHeight / 2
            return "M\(x1 + radius) \(y1)H\(leave)V\(edge)H\(arrive)V\(y2)H\(x2 - radius)"
        }
    }

    /// Aether draws the same lines as curves.
    static func aetherPath(_ line: MapLayout.Line, _ layout: MapLayout) -> String {
        guard let a = layout.node(line.from), let b = layout.node(line.to) else { return "" }
        let (x1, y1, x2, y2) = (x(a.column), y(a.lane), x(b.column), y(b.lane))
        switch line.route {
        case .straight:
            return "M\(x1 + radius) \(y1)H\(x2 - radius)"
        case .over:
            let rise = min(laneHeight - 8, 30 + 9 * (b.column - a.column))
            return "M\(x1) \(y1 - radius)Q\((x1 + x2) / 2) \(y1 - rise) \(x2) \(y2 - radius)"
        case .across:
            let pull = max(columnWidth / 2, (x2 - x1) / 2)
            return "M\(x1 + radius) \(y1)C\(x1 + radius + pull) \(y1) \(x2 - radius - pull) \(y2) \(x2 - radius) \(y2)"
        }
    }

    private static func map(_ board: Board, _ layout: MapLayout) -> String {
        let width = labelWidth + columnWidth * max(layout.columns, 1) + 10
        let height = 8 + laneHeight * max(layout.lanes.count, 1)
        var out = "<svg class=\"plan\" viewBox=\"0 0 \(width) \(height)\" role=\"group\" aria-label=\"Map of the plan: a lane per track, lines from each step to the steps that come after it\">\n"

        out += "<g class=\"lanes\">\n"
        for (index, track) in board.plan.tracks.enumerated() {
            let views = board.views(in: track)
            let done = views.filter(\.done).count
            let top = 4 + laneHeight * index
            let mid = y(index)
            out += "<g class=\"lane\(track.state == .parked ? " parked" : "")\" data-track=\"\(attr(track.id))\">"
            out += "<rect class=\"lane-bg\" x=\"0\" y=\"\(top)\" width=\"\(width)\" height=\"\(laneHeight)\"/>"
            out += "<path class=\"lane-rule\" d=\"M0 \(top)H\(width)\"/>"
            out += "<text class=\"lane-id\" x=\"12\" y=\"\(mid - 4)\">\(esc(track.id))</text>"
            out += "<text class=\"lane-count\" x=\"\(labelWidth - 22)\" y=\"\(mid - 4)\">\(done)/\(views.count)</text>"
            out += "<text class=\"lane-name\" x=\"12\" y=\"\(mid + 13)\">\(esc(track.name))\(track.state == .parked ? ", parked" : "")</text>"
            for (position, view) in views.enumerated() {
                let left = 12 + position * 7
                out += view.done
                    ? "<rect class=\"sd\" x=\"\(left)\" y=\"\(mid + 20)\" width=\"5\" height=\"9\"/>"
                    : "<rect class=\"st0\" x=\"\(left).5\" y=\"\(mid + 24).5\" width=\"4\" height=\"4\"/>"
            }
            out += "</g>\n"
        }
        out += "</g>\n<g class=\"edges\">\n"
        for line in layout.lines {
            let met = board.view(line.from)?.done == true
            let forge = forgePath(line, layout)
            out += "<path class=\"edge \(met ? "e-met" : "e-open")\" data-from=\"\(attr(line.from))\" data-to=\"\(attr(line.to))\""
            out += " d=\"\(forge)\" data-forge=\"\(forge)\" data-aether=\"\(aetherPath(line, layout))\"/>\n"
        }
        out += "</g>\n<g class=\"nodes\">\n"
        for view in board.views {
            guard let node = layout.node(view.step.id) else { continue }
            let step = view.step
            let isNext = board.next == step.id
            let number = step.id.split(separator: "-").last.map(String.init) ?? step.id
            var said = "\(step.id) \(step.title): \(view.label)"
            if step.extraMile == true { said += ", extra mile" }
            if isNext { said += ", the next step" }
            out += "<a class=\"node st s-\(view.state.rawValue)\(isNext ? " is-next" : "")\" id=\"n-\(attr(step.id))\" href=\"#d-\(attr(step.id))\" \(data(view))"
            out += " data-deps=\"\(attr(step.deps.joined(separator: " ")))\" data-lane=\"\(node.lane)\" data-col=\"\(node.column)\""
            out += " transform=\"translate(\(x(node.column)) \(y(node.lane)))\" aria-label=\"\(attr(said))\">"
            out += "<title>\(esc(said))</title><rect class=\"hit\" x=\"-\(isNext ? 29 : 21)\" y=\"-21\" width=\"\(isNext ? 58 : 42)\" height=\"42\"/>"
            out += markShape(view.label, extra: step.extraMile == true, next: isNext)
            out += "<text class=\"num\" y=\"32\">\(esc(number))</text></a>\n"
        }
        return out + "</g>\n</svg>\n"
    }

    // MARK: One step

    private static func detail(_ view: StepView, _ board: Board, _ rootHref: String?) -> String {
        let step = view.step
        var out = "<section class=\"detail\" id=\"d-\(esc(step.id))\">\n<a class=\"close\" href=\"#-\">Close <kbd>esc</kbd></a>\n"
        out += "<div class=\"blk head\">\n<p class=\"crumb\">\(esc(view.track.name)), \(step.kind.rawValue)</p>\n"
        out += "<h2>\(icon(view, board))<span class=\"id\">\(esc(step.id))</span> \(esc(step.title))</h2>\n"
        out += "<p>\(badges(view))</p>\n<p class=\"gives\">\(esc(step.gives))</p>\n"
        if view.done { out += "<p class=\"done-on\">\(doneLine(view))</p>\n" }
        if let why = board.whyNot(step.id) { out += "<p class=\"why\">\(esc(why))</p>\n" }
        if view.waitsOnYou { out += "<p class=\"you\">Needs you: \(esc(needed(view)))</p>\n" }
        out += buttons(view)
        out += "</div>\n"

        out += "<div class=\"blk\">\n<h3>Status</h3>\n<ul>\n<li>steps.json: \(step.status.rawValue)</li>\n"
        for reading in view.readings {
            out += "<li>\(esc(reading.name)): \(reading.text.map { esc($0) } ?? "couldn't be read")</li>\n"
        }
        out += "</ul>\n"
        if let first = view.readings.first {
            if view.recordDecides {
                out += "<p>The status comes from \(esc(first.name)).</p>\n"
                if view.disagrees {
                    out += "<p class=\"warn\">steps.json says \(step.status.rawValue); the record says \(view.done ? "done" : "not done"). The record is shown.</p>\n"
                }
            } else if let text = first.text {
                out += "<p class=\"warn\">\(esc(first.name)) reads “\(esc(text))”, which doesn't say whether this step is done, so the status is the one in steps.json.</p>\n"
            } else {
                out += "<p class=\"warn\">\(esc(first.name)) couldn't be read, so the status is the one in steps.json.</p>\n"
            }
        } else {
            out += "<p>No record is named for this step, so the status is the one in steps.json.</p>\n"
        }
        out += "</div>\n"

        func links(_ title: String, _ ids: [String], _ empty: String, _ after: String = "") -> String {
            var list = "<div class=\"blk\">\n<h3>\(title)</h3>\n"
            guard !ids.isEmpty else { return list + "<p class=\"dim\">\(empty)</p>\n</div>\n" }
            list += "<ul>\n"
            for id in ids {
                let state = board.view(id).map { " <span class=\"dim\">\($0.label)</span>" } ?? ""
                list += "<li>\(link(id, board, mark: true))\(state)</li>\n"
            }
            return list + "</ul>\n\(after)</div>\n"
        }
        out += links("Comes after", step.deps, "Nothing. It doesn't depend on another step.")
        let all = view.waiting > view.dependents.count
            ? "<p class=\"dim\">\(view.waiting) steps wait on it in all, counting the ones behind these.</p>\n" : ""
        out += links("Waiting on it", view.dependents, "Nothing depends on it.", all)

        if let note = step.note { out += "<div class=\"blk\">\n<h3>Note</h3>\n<p>\(esc(note))</p>\n</div>\n" }

        var refs: [String] = []
        if let id = step.refs?.decision { refs.append("Decision \(esc(id)), docs/decisions.md") }
        if let id = step.refs?.proof { refs.append("Proof \(esc(id)), docs/proofs.md") }
        if let number = step.refs?.issue { refs.append("GitHub issue #\(number)") }
        if let path = step.evidence {
            if view.evidenceExists, let rootHref {
                refs.append("Evidence: <a class=\"out\" href=\"\(attr(rootHref + path))\">\(esc(path))</a>")
            } else {
                refs.append("Evidence: \(esc(path))" + (view.evidenceExists ? "" : " <span class=\"warn\">(not found)</span>"))
            }
        }
        if !refs.isEmpty {
            out += "<div class=\"blk\">\n<h3>References</h3>\n<ul>\n" + refs.map { "<li>\($0)</li>\n" }.joined() + "</ul>\n</div>\n"
        }

        if !view.done {
            out += "<div class=\"blk\">\n<h3>Starting it</h3>\n" + start(view) + "</div>\n"
        }
        if case .present(let path, let text) = view.goal {
            out += "<div class=\"blk wide\">\n<h3>Goal <span class=\"dim\">\(esc(path))</span></h3>\n<pre>\(esc(text))</pre>\n</div>\n"
        }
        if case .present(let path, let text) = view.prompt {
            out += "<div class=\"blk wide\">\n<h3>Prompt <span class=\"dim\">\(esc(path))</span></h3>\n<pre>\(esc(text))</pre>\n</div>\n"
        }
        return out + "</section>\n"
    }

    private static let keys = """
    <div id="keys" role="dialog" aria-label="Keys" hidden>
    <div class="keys-card">
    <h2>Keys</h2>
    <dl>
    <dt><kbd>←</kbd> <kbd>→</kbd> <kbd>↑</kbd> <kbd>↓</kbd></dt><dd>Move between steps on the map (also <kbd>h</kbd> <kbd>j</kbd> <kbd>k</kbd> <kbd>l</kbd>)</dd>
    <dt><kbd>enter</kbd></dt><dd>Open the step</dd>
    <dt><kbd>n</kbd></dt><dd>Go to the next step</dd>
    <dt><kbd>s</kbd></dt><dd>Copy its start line</dd>
    <dt><kbd>g</kbd></dt><dd>Copy its /goal command</dd>
    <dt><kbd>p</kbd></dt><dd>Copy its prompt</dd>
    <dt><kbd>i</kbd></dt><dd>Copy its id</dd>
    <dt><kbd>e</kbd></dt><dd>Copy its evidence path</dd>
    <dt><kbd>/</kbd></dt><dd>Filter by text</dd>
    <dt><kbd>y</kbd></dt><dd>Needs you only</dd>
    <dt><kbd>x</kbd></dt><dd>Hide extra miles</dd>
    <dt><kbd>c</kbd></dt><dd>Clear filters</dd>
    <dt><kbd>v</kbd></dt><dd>Switch the look</dd>
    <dt><kbd>esc</kbd></dt><dd>Close the step, this list, or leave the filter</dd>
    <dt><kbd>?</kbd></dt><dd>Show or hide this list</dd>
    </dl>
    </div>
    </div>

    """
}

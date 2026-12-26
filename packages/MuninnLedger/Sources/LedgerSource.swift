import Foundation
import MuninnCore

/// Where the Ledger gets its sightings: the app asks the helper
/// (`HelperLedgerSource`), and the debug `muninn-ledger` uses synthetic data or
/// a copy of a database. The grouping and the views never know which one.
public protocol LedgerSource: Sendable {
    /// Up to `limit` sightings older than `before` (nil: from the newest), newest first.
    func page(before: TimelineCursor?, limit: Int) async throws -> LedgerPage
    /// An item's whole plain text; nil if it has none.
    func fullText(itemID: Int64) async throws -> String?
}

public struct LedgerPage: Sendable, Equatable {
    public let entries: [LedgerEntry]
    /// True when older sightings exist past the last one here.
    public let hasMore: Bool

    public init(entries: [LedgerEntry], hasMore: Bool) {
        self.entries = entries
        self.hasMore = hasMore
    }

    public init(_ page: TimelinePage) {
        self.init(entries: page.events.map(LedgerEntry.init), hasMore: page.hasMore)
    }
}

public enum LedgerSourceError: Error, Equatable, CustomStringConvertible {
    /// The helper isn't answering: starting, restarting or stopped.
    case helperUnavailable
    /// The item was deleted since the timeline was read.
    case itemGone
    case failed(String)

    public var description: String {
        switch self {
        case .helperUnavailable: "Muninn's helper isn't answering."
        case .itemGone: "This clip was deleted."
        case .failed(let message): message
        }
    }
}

/// Made-up clipboard history with *realistic timestamps*, built so the episode
/// boundary can be felt: tight bursts inside a task, honest gaps between tasks,
/// and the occasional lone copy. Nothing here comes from a real database.
///
/// Timestamps are anchored to "today" at build time so the diary's running
/// heads read TODAY / YESTERDAY. The minute offsets are what matter: they are
/// the test of whether a 10-minute gap splits work the way it actually felt.
public struct SyntheticLedgerSource: LedgerSource {
    public init() {}

    public func page(before: TimelineCursor?, limit: Int) async throws -> LedgerPage {
        let older = Self.entries
            .sorted { ($0.capturedAt, $0.id) > ($1.capturedAt, $1.id) }
            .filter { entry in before.map { (entry.capturedAt, entry.id) < ($0.capturedAt, $0.eventID) } ?? true }
        return LedgerPage(entries: Array(older.prefix(limit)), hasMore: older.count > limit)
    }

    public func fullText(itemID: Int64) async throws -> String? {
        Self.entries.first { $0.itemID == itemID }?.text
    }

    private static var cal: Calendar { .current }

    /// A sighting at `day` days ago, at local `hh:mm`.
    private static func at(_ daysAgo: Int, _ hh: Int, _ mm: Int) -> Date {
        let startOfToday = cal.startOfDay(for: Date())
        let day = cal.date(byAdding: .day, value: -daysAgo, to: startOfToday)!
        return cal.date(bySettingHour: hh, minute: mm, second: 0, of: day)!
    }

    // Ids: event ids are globally unique (1xx…); item ids (second arg) repeat
    // when the same clip is seen again, which is how `seen ×N` arises.
    public static let entries: [LedgerEntry] = [

        // ── TODAY ─────────────────────────────────────────────────────────
        // An afternoon debugging episode: 14:01 → 14:19, gaps of 1–6 min, well
        // inside 10 min, so it reads as one scene of work across three apps.
        LedgerEntry(id: 101, itemID: 1, capturedAt: at(0, 14, 1), app: "Safari",
                    kind: .text, url: "https://www.sqlite.org/fts5.html#the_trigram_tokenizer"),
        LedgerEntry(id: 102, itemID: 2, capturedAt: at(0, 14, 2), app: "Xcode", kind: .text,
                    text: "let store = try Store(\n    path: dbURL,\n    mode: .readWrite)"),
        LedgerEntry(id: 103, itemID: 3, capturedAt: at(0, 14, 3), app: "Terminal", kind: .text,
                    text: "FTS5 checksum mismatch in search_index"),
        LedgerEntry(id: 104, itemID: 4, capturedAt: at(0, 14, 9), app: "Safari", kind: .text,
                    text: "PRAGMA quick_check"),
        LedgerEntry(id: 105, itemID: 5, capturedAt: at(0, 14, 19), app: "Xcode", kind: .text,
                    text: "_ = try db.ftsRead()  // refresh the cursor first", seenCount: 3),

        // A lone copy, 80 min later: a stray. No frame, just a row.
        LedgerEntry(id: 110, itemID: 10, capturedAt: at(0, 15, 40), app: "Mail", kind: .text,
                    text: "Rua das Flores 212, apto 74 — São Paulo, SP, 01407-200"),

        // A late-morning writing episode: notes and a reference, 11:02 → 11:14.
        LedgerEntry(id: 120, itemID: 20, capturedAt: at(0, 11, 2), app: "Notes", kind: .text,
                    text: "Odin's two ravens, Huginn and Muninn, fly over the world each day and come back at night to tell him everything they have seen. Huginn is thought; Muninn is memory."),
        LedgerEntry(id: 121, itemID: 21, capturedAt: at(0, 11, 5), app: "Safari", kind: .text,
                    url: "https://en.wikipedia.org/wiki/Huginn_and_Muninn"),
        LedgerEntry(id: 122, itemID: 22, capturedAt: at(0, 11, 14), app: "Pages", kind: .richText,
                    text: "Quarterly notes — revenue up 12%, hiring paused until March.", byteSize: 4_812),

        // ── YESTERDAY ─────────────────────────────────────────────────────
        // A design review: Figma colours and a screenshot, 09:12 → 09:31.
        LedgerEntry(id: 201, itemID: 30, capturedAt: at(1, 9, 12), app: "Figma", kind: .text,
                    text: "#E9E4D8"),
        LedgerEntry(id: 202, itemID: 31, capturedAt: at(1, 9, 14), app: "Figma", kind: .image,
                    byteSize: 1_283_904),
        LedgerEntry(id: 203, itemID: 32, capturedAt: at(1, 9, 20), app: "Safari", kind: .text,
                    url: "https://developer.apple.com/design/human-interface-guidelines/color"),
        LedgerEntry(id: 204, itemID: 33, capturedAt: at(1, 9, 31), app: "Figma", kind: .text,
                    text: "#171716"),

        // The border case, on purpose: 10:52, then 11:03 — an 11-minute gap.
        // With gap = 10 min these are two episodes (two strays); nudge the gap
        // to 12 min and they merge. This is the pair to watch when tuning.
        LedgerEntry(id: 210, itemID: 40, capturedAt: at(1, 10, 52), app: "Slack", kind: .text,
                    text: "can you review the PR when you get a sec?"),
        LedgerEntry(id: 211, itemID: 41, capturedAt: at(1, 11, 3), app: "Safari", kind: .text,
                    url: "https://github.com/jeanlucaslima/muninn/pull/42/files"),

        // An afternoon shipping episode with a pinned command, 16:02 → 16:40.
        LedgerEntry(id: 220, itemID: 50, capturedAt: at(1, 16, 2), app: "Terminal", kind: .text,
                    text: "swift build -c release --product muninnd"),
        LedgerEntry(id: 221, itemID: 51, capturedAt: at(1, 16, 9), app: "Terminal", kind: .text,
                    text: "ssh deploy@staging.example.net -p 2222", isPinned: true, seenCount: 14),
        LedgerEntry(id: 222, itemID: 52, capturedAt: at(1, 16, 12), app: "Xcode", kind: .text,
                    text: "func handle(_ event: WebhookEvent) async throws {\n    try await store.save(event)\n    metrics.increment(\"webhook.handled\")\n}"),
        LedgerEntry(id: 223, itemID: 53, capturedAt: at(1, 16, 40), app: "Preview", kind: .pdf,
                    fileName: nil, byteSize: 220_416),

        // ── THREE DAYS AGO ────────────────────────────────────────────────
        // A scattered day: copies ~55 min apart, so every one is a stray — no
        // frames at all, a day that was never really "a session". It also
        // carries the non-text reader kinds (a file, a colour-as-text, a PDF
        // elsewhere). (The 3-hour `maxSpan` cut is exercised in the unit tests,
        // where rapid-fire timestamps are cheap to generate.)
        LedgerEntry(id: 301, itemID: 60, capturedAt: at(3, 13, 0), app: "Finder", kind: .file,
                    url: "file:///Users/synthetic/invoice-2026-11.pdf", fileName: "invoice-2026-11.pdf"),
        LedgerEntry(id: 302, itemID: 61, capturedAt: at(3, 13, 55), app: "Numbers", kind: .text,
                    text: "=SUMIF(Sheet1!B:B, \">0\", Sheet1!C:C)"),
        LedgerEntry(id: 303, itemID: 62, capturedAt: at(3, 14, 50), app: "Numbers", kind: .text,
                    text: "R$ 18.420,00"),
        LedgerEntry(id: 304, itemID: 63, capturedAt: at(3, 15, 45), app: "Mail", kind: .text,
                    text: "Grüße aus São Paulo — 東京で会いましょう ☕️"),
        LedgerEntry(id: 305, itemID: 64, capturedAt: at(3, 16, 40), app: "Numbers", kind: .text,
                    text: "forecast_q1.numbers"),

        // A single contact copied once that day: a stray.
        LedgerEntry(id: 310, itemID: 70, capturedAt: at(3, 18, 12), app: "Contacts", kind: .text,
                    text: "+55 11 95555-0142"),
    ]
}

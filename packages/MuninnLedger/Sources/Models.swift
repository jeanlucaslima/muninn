import Foundation
import MuninnCore

// The Keeper's Ledger — read-side models (design docs/designs/keepers-ledger.md §2–4).
//
// Everything here is derived from the log the store already keeps: one
// `LedgerEntry` is one row of `capture_events` joined to its `content_items`
// row. Episodes and days are *projections* — computed at read time, never
// stored (§3). These types carry no I/O and no SwiftUI, so the episode math
// can be unit-tested and lifted into production unchanged.

/// One sighting: a single `capture_events` row with just enough of its item to
/// render a timeline row. The reader asks its source for the full text.
public struct LedgerEntry: Identifiable, Sendable, Equatable {
    /// The capture event id — unique per sighting, so a clip seen three times
    /// is three entries (§2, "the same snippet in three scenes is three memories").
    public let id: Int64
    /// The `content_items` id the sighting points at.
    public let itemID: Int64
    public let capturedAt: Date
    /// `capture_events.source_app_name`; nil when unknown.
    public let app: String?
    public let kind: ItemKind
    /// Plain text for text/code/html clips; nil for images, PDFs and file
    /// references. In the timeline it's cut to `MuninnLimits.previewCharacters`.
    public let text: String?
    /// A link's URL, when the clip is a link.
    public let url: String?
    /// A file reference's name, when the clip is a file.
    public let fileName: String?
    /// Size of the primary representation, when known.
    public let byteSize: Int64?
    public let isPinned: Bool
    /// `content_items.capture_count` — how many times this clip was ever seen.
    public let seenCount: Int

    public init(
        id: Int64, itemID: Int64, capturedAt: Date, app: String?, kind: ItemKind,
        text: String? = nil, url: String? = nil, fileName: String? = nil,
        byteSize: Int64? = nil, isPinned: Bool = false, seenCount: Int = 1
    ) {
        self.id = id
        self.itemID = itemID
        self.capturedAt = capturedAt
        self.app = app
        self.kind = kind
        self.text = text
        self.url = url
        self.fileName = fileName
        self.byteSize = byteSize
        self.isPinned = isPinned
        self.seenCount = seenCount
    }

    /// Where this sighting sits in the capture log.
    public var cursor: TimelineCursor { TimelineCursor(capturedAt: capturedAt, eventID: id) }

    /// False when `text` may have been cut. SQLite cuts by code point, so
    /// count those, not Swift characters.
    var hasFullText: Bool { (text?.unicodeScalars.count ?? 0) < MuninnLimits.previewCharacters }

    func with(text: String?) -> LedgerEntry {
        LedgerEntry(id: id, itemID: itemID, capturedAt: capturedAt, app: app, kind: kind, text: text, url: url,
                    fileName: fileName, byteSize: byteSize, isPinned: isPinned, seenCount: seenCount)
    }

    /// The same sighting, with what can change about its item taken from `other`.
    func withItemFacts(of other: LedgerEntry) -> LedgerEntry {
        LedgerEntry(id: id, itemID: itemID, capturedAt: capturedAt, app: app, kind: kind, text: text, url: url,
                    fileName: fileName, byteSize: byteSize, isPinned: other.isPinned, seenCount: other.seenCount)
    }

    /// A one-line, whitespace-collapsed preview for a timeline row.
    public var preview: String {
        if let fileName { return fileName }
        if let url { return LedgerText.collapse(url) }
        if let text {
            let p = LedgerText.collapse(text)
            return p.isEmpty ? Self.placeholder(kind) : p
        }
        return Self.placeholder(kind)
    }

    static func placeholder(_ kind: ItemKind) -> String {
        switch kind {
        case .image: "Image"
        case .pdf: "PDF"
        case .richText: "Rich text"
        case .html: "Web content"
        case .file: "File"
        case .other: "Other content"
        case .text: "(empty)"
        }
    }
}

/// The one tunable that shapes the whole book (§2). Changing `gap` re-rules
/// everything instantly and loses nothing, because episodes aren't stored.
public struct EpisodeConfig: Sendable, Equatable {
    /// No silence longer than this stays inside one episode.
    public var gap: TimeInterval
    /// A hard cut, so an all-day trickle isn't one episode.
    public var maxSpan: TimeInterval

    public init(gap: TimeInterval, maxSpan: TimeInterval) {
        self.gap = gap
        self.maxSpan = maxSpan
    }

    /// The design default: a 10-minute gap, a 3-hour hard cap. **The one number
    /// to tune** — see the note in the executable and §9 of the design.
    public static let `default` = EpisodeConfig(gap: 10 * 60, maxSpan: 3 * 60 * 60)
}

/// A run of sightings with no gap longer than `EpisodeConfig.gap`. Entries are
/// held oldest-first, the way you lived them. A one-entry episode is a *stray*
/// (§2) and renders as a plain row with no frame.
public struct Episode: Identifiable, Sendable, Equatable {
    /// Oldest first.
    public let entries: [LedgerEntry]
    /// Distinct source apps, in the order they first appear.
    public let apps: [String]
    /// The never-generated header, e.g. `14:01–14:19 · Safari, Xcode · 7 seen`.
    public let header: String
    /// True while older sightings that could belong here haven't been loaded.
    public let isPartial: Bool

    public var id: Int64 { entries.first?.id ?? 0 }
    public var start: Date { entries.first?.capturedAt ?? .distantPast }
    public var end: Date { entries.last?.capturedAt ?? .distantPast }
    public var isStray: Bool { entries.count == 1 && !isPartial }

    public init(entries: [LedgerEntry], apps: [String], header: String, isPartial: Bool = false) {
        self.isPartial = isPartial
        self.entries = entries
        self.apps = apps
        self.header = header
    }
}

/// One day of the ledger: a diary-style running head, then its episodes newest
/// first (the top of the page is the most recent thing you did).
public struct LedgerDay: Identifiable, Sendable, Equatable {
    /// Start of the calendar day.
    public let date: Date
    /// e.g. `TODAY · 25 DECEMBER`, `YESTERDAY · 24 DECEMBER`, `TUESDAY · 22 DECEMBER`.
    public let heading: String
    /// Newest episode first.
    public let episodes: [Episode]

    public var id: Date { date }

    public init(date: Date, heading: String, episodes: [Episode]) {
        self.date = date
        self.heading = heading
        self.episodes = episodes
    }
}

/// How the reader should present a clip (§4). Derived from the clip, never
/// stored — the same explainable heuristic production would use.
public enum ReaderKind: Sendable, Equatable {
    case text
    case code
    case link
    case file
    case image
    case pdf
    /// Anything else with no text body.
    case opaque

    public static func of(_ entry: LedgerEntry) -> ReaderKind {
        switch entry.kind {
        case .image: return .image
        case .pdf: return .pdf
        case .file: return .file
        default: break
        }
        if entry.url != nil { return .link }
        guard let text = entry.text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .opaque
        }
        return looksLikeCode(text) ? .code : .text
    }

    /// A deliberately simple, explainable guess: multi-line text that carries
    /// code punctuation or indented lines reads as code. No language detection,
    /// no model — just marks the reader can justify.
    static func looksLikeCode(_ text: String) -> Bool {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        guard lines.count >= 2 else {
            // A single line is code only if it's clearly a shell/command form.
            return text.contains(" -") && text.contains("/") && !text.contains(" the ")
        }
        let indented = lines.contains { $0.hasPrefix("    ") || $0.hasPrefix("\t") }
        let tokens = ["{", "}", ";", "func ", "let ", "var ", "=>", "import ", "def ",
                      "class ", "return ", "()", "#include", "<-", "::"]
        let hasToken = tokens.contains { text.contains($0) }
        return indented || hasToken
    }
}

public extension LedgerEntry {
    /// A timeline event as the helper (or a store copy) reports it. For a file
    /// reference the item's preview is the file name, as in the panel.
    init(_ event: TimelineEvent) {
        let item = event.item
        let isFile = item.kind == .file
        self.init(
            id: event.id, itemID: item.id, capturedAt: event.capturedAt, app: event.sourceAppName, kind: item.kind,
            text: isFile ? nil : item.preview, fileName: isFile ? item.preview : nil,
            byteSize: item.byteSize, isPinned: item.isPinned, seenCount: item.captureCount)
    }

    /// The reader's header title, or **nil when it would merely repeat the body**
    /// — so a short text or code clip is never printed as both title and body
    /// (the reader shows the full text underneath). Links, files and media keep a
    /// title (host, filename, kind); the link's host is therefore not repeated in
    /// the body view.
    func readerTitle(kind: ReaderKind) -> String? {
        switch kind {
        case .link:  return URL(string: url ?? "")?.host ?? preview
        case .image: return "Image"
        case .pdf:   return "PDF"
        case .file:  return fileName ?? "File"
        case .text, .code, .opaque:
            let candidate = preview
            let body = LedgerText.collapse(text ?? "")
            return candidate == body ? nil : candidate
        }
    }
}

/// Foundation-only formatting shared by the grouping math and the views, so a
/// header built in a test reads the same as one drawn on screen.
public enum LedgerText {
    /// Collapses runs of whitespace to single spaces; `(empty)` when nothing is left.
    public static func collapse(_ s: String) -> String {
        let parts = s.split(whereSeparator: { $0.isWhitespace || $0.isNewline })
        return parts.isEmpty ? "" : parts.joined(separator: " ")
    }

    public static func hm(_ date: Date, calendar: Calendar = .current) -> String {
        formatter(for: calendar, format: "HH:mm").string(from: date)
    }

    /// The day running head. `TODAY` / `YESTERDAY` for the two most recent days,
    /// otherwise the weekday.
    public static func heading(for startOfDay: Date, calendar: Calendar = .current, now: Date = Date()) -> String {
        let dayMonth = formatter(for: calendar, format: "d MMMM").string(from: startOfDay).uppercased()
        if calendar.isDate(startOfDay, inSameDayAs: now) {
            return "TODAY · \(dayMonth)"
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: now)),
           calendar.isDate(startOfDay, inSameDayAs: yesterday) {
            return "YESTERDAY · \(dayMonth)"
        }
        let weekday = formatter(for: calendar, format: "EEEE").string(from: startOfDay).uppercased()
        return "\(weekday) · \(dayMonth)"
    }

    /// e.g. `Thu 24 Dec 14:02` — provenance, reader headers.
    public static func stamp(_ date: Date, calendar: Calendar = .current) -> String {
        formatter(for: calendar, format: "EEE d MMM HH:mm").string(from: date)
    }

    private static func formatter(for calendar: Calendar, format: String) -> DateFormatter {
        let f = DateFormatter()
        f.calendar = calendar
        f.locale = calendar.locale ?? Locale(identifier: "en_US_POSIX")
        f.timeZone = calendar.timeZone
        f.dateFormat = format
        return f
    }
}

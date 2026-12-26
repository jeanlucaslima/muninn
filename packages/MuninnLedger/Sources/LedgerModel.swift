import Foundation
import MuninnCore

/// One row of the timeline as the view draws it: an entry plus the episode
/// decoration it carries. Only entries are rows; day and episode headers ride
/// on top of the first entry of their group, so the SwiftUI `List` has exactly
/// one selectable element per sighting.
public struct TimelineRow: Identifiable, Sendable, Equatable {
    public let entry: LedgerEntry
    /// Non-nil only on the first row of a non-stray episode.
    public let episodeHeader: String?
    /// True for every row inside a non-stray episode (draws the left rule).
    public let ruled: Bool
    public let isFirstInEpisode: Bool
    public let isLastInEpisode: Bool
    public var id: Int64 { entry.id }
}

/// The Ledger's view state. `@MainActor`, so it is `Sendable` and safe to
/// capture in the key-event monitor. Navigation is written as plain functions
/// over the derived order, so it can be unit-tested without a window.
@MainActor
@Observable
public final class LedgerModel {
    public private(set) var days: [LedgerDay] = []
    public var selection: Int64?
    public var readerOpen: Bool = true
    public private(set) var config: EpisodeConfig

    /// Where the first load stands; the window renders each case rather than
    /// ever synthesising a fake session.
    public private(set) var loadState: LedgerLoadState = .loading
    /// The live recording state for the eye; `.unknown` until the first poll.
    public private(set) var recording: RecordingState = .unknown
    /// A non-nil banner marks the data as not real history, e.g. "Synthetic data".
    public let banner: String?
    /// Drives the Settings sheet; the menu item and ⌘, flip it.
    public var settingsOpen: Bool = false

    private let source: LedgerSource
    private let calendar: Calendar
    private let gapStore: GapStore?
    private let statusProvider: (any RecordingStatusProviding)?
    /// Newest first, with no gaps: everything from the newest sighting to the last one here.
    private var entries: [LedgerEntry] = []
    /// True while the log goes on before the oldest loaded entry.
    public private(set) var hasOlder = false
    /// Why the last `loadOlder` failed; nil once one works.
    public private(set) var olderError: String?
    private var isLoadingOlder = false
    /// Why the timeline on screen may be out of date; nil when the last refresh worked.
    public private(set) var staleReason: String?
    /// The row to bring into view, set only when the user moves the selection
    /// with the keyboard, so a refresh never scrolls.
    public private(set) var reveal: Reveal?
    /// The day the headings were written for (TODAY, YESTERDAY).
    private var headingsDay: Date?
    private let now: () -> Date
    /// The selected clip with its whole text, once read.
    private var fullEntry: LedgerEntry?
    /// Why the selected clip's whole text couldn't be read.
    public private(set) var readingError: String?
    /// The last queued read of the source; each waits for the one before.
    private var lastRead: Task<Void, Never>?

    public init(
        source: LedgerSource,
        config: EpisodeConfig = .default,
        calendar: Calendar = .current,
        gapStore: GapStore? = nil,
        gapOverride: TimeInterval? = nil,
        statusProvider: (any RecordingStatusProviding)? = nil,
        banner: String? = nil,
        now: @escaping () -> Date = Date.init
    ) {
        self.now = now
        self.source = source
        self.calendar = calendar
        self.gapStore = gapStore
        self.statusProvider = statusProvider
        self.banner = banner
        // An explicit override wins for this run and isn't saved; then the gap
        // set in Settings; then the default.
        var config = config
        if let gap = gapOverride ?? gapStore?.loadGap() {
            config.gap = TimeInterval(EpisodeGapLimits.clampMinutes(Int((gap / 60).rounded())) * 60)
        }
        self.config = config
    }

    public var loadedCount: Int { entries.count }
    var newestID: Int64? { entries.first?.id }

    /// Reads the first page, or everything loaded so far again.
    public func load() async {
        await inTurn { [self] in await refresh(everythingLoaded: true) }
    }

    /// Keeps the timeline current while the window is open: new captures show
    /// up by themselves, and a window opened before the helper was ready fills
    /// in once it answers. Ends when the calling task is cancelled.
    public func follow(every interval: Duration = .seconds(2)) async {
        while !Task.isCancelled {
            await inTurn { [self] in await refresh(everythingLoaded: false) }
            try? await Task.sleep(for: interval)
        }
    }

    /// Reads from the newest sighting down, far enough to join what's loaded
    /// (or past its end), and swaps that part in. Nothing changes on failure.
    private func refresh(everythingLoaded: Bool) async {
        let limit = everythingLoaded || entries.isEmpty ? MuninnLimits.timelinePageEvents : Self.followPageEvents
        let target = everythingLoaded ? entries.last : entries.first
        var fresh: [LedgerEntry] = []
        var hasMore = false
        do {
            repeat {
                let page = try await source.page(before: fresh.last?.cursor, limit: limit)
                fresh += page.entries
                hasMore = page.hasMore && !page.entries.isEmpty
            } while hasMore && target.map { Self.isNewer(fresh[fresh.count - 1], than: $0) } ?? false
        } catch {
            if entries.isEmpty {
                loadState = error as? LedgerSourceError == .helperUnavailable ? .unavailable : .failed(Self.message(for: error))
            } else {
                staleReason = Self.message(for: error)
            }
            return
        }

        var merged = fresh
        if hasMore, let end = fresh.last {
            // Older rows stay, with the pin and count their item has now.
            let current = Dictionary(fresh.map { ($0.itemID, $0) }, uniquingKeysWith: { first, _ in first })
            let rest = entries.filter { Self.isNewer(end, than: $0) }
            merged += rest.map { entry in current[entry.itemID].map(entry.withItemFacts(of:)) ?? entry }
            if !rest.isEmpty { hasMore = hasOlder }
        }
        staleReason = nil
        if merged != entries || hasMore != hasOlder || calendar.startOfDay(for: now()) != headingsDay {
            let previousOrder = displayOrder
            entries = merged
            hasOlder = hasMore
            regroup()
            keepSelection(from: previousOrder)
        }
        loadState = entries.isEmpty ? .empty : .loaded
    }

    /// Events asked for by each `follow` step; it asks for more if that many
    /// aren't enough to reach what's already loaded.
    static let followPageEvents = 50

    private static func isNewer(_ a: LedgerEntry, than b: LedgerEntry) -> Bool {
        (a.capturedAt, a.id) > (b.capturedAt, b.id)
    }

    /// If the selected sighting is gone, selects the nearest one that was next
    /// to it on screen.
    private func keepSelection(from previousOrder: [Int64]) {
        let order = displayOrder
        let present = Set(order)
        if let selection, present.contains(selection) { return }
        guard let selection, let index = previousOrder.firstIndex(of: selection) else {
            self.selection = order.first
            return
        }
        self.selection = previousOrder[index...].first(where: present.contains)
            ?? previousOrder[..<index].last(where: present.contains)
            ?? order.first
    }

    /// Adds the next page of older sightings, when the timeline's end is in sight.
    public func loadOlder() async {
        guard hasOlder, !isLoadingOlder else { return }
        isLoadingOlder = true
        await inTurn { [self] in
            defer { isLoadingOlder = false }
            guard hasOlder, let oldest = entries.last else { return }
            do {
                let page = try await source.page(before: oldest.cursor, limit: MuninnLimits.timelinePageEvents)
                entries += page.entries
                hasOlder = page.hasMore
                olderError = nil
                regroup()
            } catch {
                olderError = Self.message(for: error)
            }
        }
    }

    /// Runs reads one at a time, so none merges into a timeline that changed under it.
    private func inTurn(_ read: @escaping @MainActor () async -> Void) async {
        let previous = lastRead
        let task = Task {
            await previous?.value
            await read()
        }
        lastRead = task
        await task.value
    }

    // MARK: - Reader

    /// What the reader shows: the selected clip with its whole text, or nil
    /// while that is still being read. If reading failed it's the cut text,
    /// and `readingError` says so.
    public var readerEntry: LedgerEntry? {
        guard let entry = selectedEntry else { return nil }
        if entry.hasFullText || readingError != nil { return entry }
        return fullEntry?.itemID == entry.itemID ? entry.with(text: fullEntry?.text) : nil
    }

    /// Reads the selected clip's whole text if the timeline only has its start.
    public func readSelection() async {
        readingError = nil
        guard let entry = selectedEntry, !entry.hasFullText, fullEntry?.itemID != entry.itemID else { return }
        do {
            let text = try await source.fullText(itemID: entry.itemID)
            guard selectedEntry?.itemID == entry.itemID else { return }
            fullEntry = entry.with(text: text)
        } catch {
            guard selectedEntry?.itemID == entry.itemID, !Task.isCancelled else { return }
            readingError = Self.message(for: error)
            if error as? LedgerSourceError == .itemGone { await reload() }
        }
    }

    /// Re-reads everything loaded so far (⌘R, and when the window gets focus),
    /// so deletions and pins far down show too. Keeps the selection and scroll.
    public func reload() async { await load() }

    private static func message(for error: Error) -> String {
        String(describing: error)
    }

    private func regroup() {
        days = EpisodeGrouping.days(from: entries, config: config, calendar: calendar, now: now(), hasOlder: hasOlder)
        headingsDay = calendar.startOfDay(for: now())
    }

    // MARK: - Recording status

    /// Polls the injected status provider while the window is open. Cancelled
    /// when the hosting `.task` tears down (window closed), so nothing lingers.
    public func pollRecording(interval: Duration = .seconds(3)) async {
        guard let statusProvider else { recording = banner != nil ? .synthetic : .unknown; return }
        while !Task.isCancelled {
            recording = statusProvider.current()
            try? await Task.sleep(for: interval)
        }
    }

    // MARK: - Tuning the one number (episodeGap)

    public var gapMinutes: Int { Int((config.gap / 60).rounded()) }

    /// Set the gap directly (the Settings control), clamped, re-ruling the book
    /// instantly and persisting the value.
    public func setGap(minutes: Int) {
        let clamped = EpisodeGapLimits.clampMinutes(minutes)
        guard clamped != gapMinutes else { return }
        config.gap = TimeInterval(clamped * 60)
        regroup()
        gapStore?.saveGap(config.gap)
    }

    /// Nudge the gap (the `[` / `]` accelerator) and re-rule, keeping selection.
    public func adjustGap(byMinutes delta: Int) {
        setGap(minutes: gapMinutes + delta)
    }

    // MARK: - Derived order

    /// The selectable rows of one day, top to bottom: episodes newest first,
    /// entries within an episode oldest first.
    public func rows(in day: LedgerDay) -> [TimelineRow] {
        var rows: [TimelineRow] = []
        for episode in day.episodes {
            let ruled = !episode.isStray
            for (i, entry) in episode.entries.enumerated() {
                rows.append(TimelineRow(
                    entry: entry,
                    episodeHeader: (ruled && i == 0) ? episode.header : nil,
                    ruled: ruled,
                    isFirstInEpisode: i == 0,
                    isLastInEpisode: i == episode.entries.count - 1))
            }
        }
        return rows
    }

    /// Every selectable row in the exact top-to-bottom order the timeline draws:
    /// days newest first, episodes newest first, entries oldest first.
    public var timelineRows: [TimelineRow] { days.flatMap { rows(in: $0) } }

    public var displayOrder: [Int64] { timelineRows.map(\.id) }

    /// The leading entry id of each episode, in display order — the ⌥↑/⌥↓ stops.
    public var episodeAnchors: [Int64] {
        days.flatMap { $0.episodes.map { $0.entries.first!.id } }
    }

    public func entry(_ id: Int64?) -> LedgerEntry? {
        guard let id else { return nil }
        return entries.first { $0.id == id }
    }

    public var selectedEntry: LedgerEntry? { entry(selection) }

    // MARK: - Navigation

    public func selectNextEntry() { move(in: displayOrder, by: 1) }
    public func selectPreviousEntry() { move(in: displayOrder, by: -1) }

    /// ⌥↓ / ⌥↑ — jump to the first entry of the next / previous episode.
    public func selectNextEpisode() { moveEpisode(by: 1) }
    public func selectPreviousEpisode() { moveEpisode(by: -1) }

    public func toggleReader() { readerOpen.toggle() }

    public struct Reveal: Equatable, Sendable {
        public let id: Int64
        /// Tells two requests for the same row apart.
        let count: Int
    }

    private func revealSelection() {
        guard let selection else { return }
        reveal = Reveal(id: selection, count: (reveal?.count ?? 0) + 1)
    }

    private func move(in order: [Int64], by delta: Int) {
        guard !order.isEmpty else { return }
        defer { revealSelection() }
        guard let current = selection, let idx = order.firstIndex(of: current) else {
            selection = delta > 0 ? order.first : order.last
            return
        }
        let next = idx + delta
        guard next >= 0, next < order.count else { return }
        selection = order[next]
    }

    private func moveEpisode(by delta: Int) {
        let anchors = episodeAnchors
        guard !anchors.isEmpty else { return }
        defer { revealSelection() }
        guard let current = selection else {
            selection = anchors.first
            return
        }
        // The episode the selection is in = the last anchor at or before it in
        // display order.
        let order = displayOrder
        guard let here = order.firstIndex(of: current) else { selection = anchors.first; return }
        let currentAnchor = anchors.last { (order.firstIndex(of: $0) ?? .max) <= here } ?? anchors[0]
        guard let anchorIdx = anchors.firstIndex(of: currentAnchor) else { return }
        let target = anchorIdx + delta
        guard target >= 0, target < anchors.count else { return }
        selection = anchors[target]
    }
}

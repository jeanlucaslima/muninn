import Testing
import Foundation
import MuninnCore
@testable import MuninnLedger

// The episode boundary is the one piece of math the whole Ledger rests on
// (design §2, §9), so it is tested on fixed timestamps in a fixed calendar —
// no clock, no locale drift.

private let utc: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    c.locale = Locale(identifier: "en_US_POSIX")
    return c
}()

private func date(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int) -> Date {
    utc.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
}

/// Id derived from the timestamp — deterministic and unique, since every test
/// here uses distinct times.
private func entry(_ at: Date, app: String? = "App", seen: Int = 1) -> LedgerEntry {
    let id = Int64(at.timeIntervalSince1970)
    return LedgerEntry(id: id, itemID: id, capturedAt: at, app: app, kind: .text,
                       text: "x", seenCount: seen)
}

private func episodes(_ entries: [LedgerEntry], gap: TimeInterval = 600, maxSpan: TimeInterval = 10800) -> [Episode] {
    EpisodeGrouping.episodes(from: entries, config: EpisodeConfig(gap: gap, maxSpan: maxSpan), calendar: utc)
}

@Suite struct EpisodeGroupingTests {

    @Test func burstWithinGapIsOneEpisode() {
        let base = date(2026, 12, 24, 14, 0)
        let eps = episodes([
            entry(base),
            entry(base.addingTimeInterval(5 * 60)),
            entry(base.addingTimeInterval(9 * 60)),
        ])
        #expect(eps.count == 1)
        #expect(eps[0].entries.count == 3)
        #expect(!eps[0].isStray)
    }

    @Test func gapLongerThanThresholdSplits() {
        let base = date(2026, 12, 24, 14, 0)
        let eps = episodes([
            entry(base),
            entry(base.addingTimeInterval(9 * 60)),
            entry(base.addingTimeInterval(9 * 60 + 11 * 60)),  // 11 min after the second
        ])
        #expect(eps.count == 2)
        #expect(eps[0].entries.count == 2)
        #expect(eps[1].isStray)
    }

    @Test func gapIsInclusiveAtTheThreshold() {
        let base = date(2026, 12, 24, 14, 0)
        // Exactly 10 min stays together; one second more splits.
        #expect(episodes([entry(base), entry(base.addingTimeInterval(600))]).count == 1)
        #expect(episodes([entry(base), entry(base.addingTimeInterval(601))]).count == 2)
    }

    @Test func loneCopyIsAStray() {
        let eps = episodes([entry(date(2026, 12, 24, 9, 0))])
        #expect(eps.count == 1)
        #expect(eps[0].isStray)
    }

    @Test func maxSpanCutsAnAllAfternoonTrickle() {
        // A copy every 8 minutes (never breaching the 10-min gap) for 3h20m.
        // The 3-hour hard cap must break it into more than one episode.
        let base = date(2026, 12, 24, 13, 0)
        let entries = stride(from: 0, through: 200 * 60, by: 8 * 60).map {
            entry(base.addingTimeInterval(TimeInterval($0)))
        }
        let eps = episodes(entries)
        #expect(eps.count >= 2)
        // No piece spans more than the cap.
        for ep in eps {
            #expect(ep.end.timeIntervalSince(ep.start) <= 10800)
        }
    }

    @Test func headerNamesTheHourAndDistinctAppsInOrder() {
        let base = date(2026, 12, 24, 14, 1)
        let eps = episodes([
            entry(base, app: "Safari"),
            entry(date(2026, 12, 24, 14, 2), app: "Xcode"),
            entry(date(2026, 12, 24, 14, 5), app: "Terminal"),
            entry(date(2026, 12, 24, 14, 6), app: "Xcode"),     // duplicate app, not repeated
            entry(date(2026, 12, 24, 14, 8), app: nil),          // unknown app dropped
        ])
        #expect(eps.count == 1)
        #expect(eps[0].apps == ["Safari", "Xcode", "Terminal"])
        #expect(eps[0].header == "14:01–14:08 · Safari, Xcode, Terminal · 5 seen")
    }

    @Test func dayGroupingIsNewestFirstEpisodesNewestFirstEntriesOldestFirst() {
        let now = date(2026, 12, 24, 23, 0)
        let entries = [
            // Dec 24 morning and afternoon episodes.
            entry(date(2026, 12, 24, 9, 0), app: "Notes"),
            entry(date(2026, 12, 24, 9, 5), app: "Notes"),
            entry(date(2026, 12, 24, 14, 0), app: "Xcode"),
            entry(date(2026, 12, 24, 14, 5), app: "Xcode"),
            // Dec 23.
            entry(date(2026, 12, 23, 16, 0), app: "Mail"),
            entry(date(2026, 12, 23, 16, 3), app: "Mail"),
        ]
        let days = EpisodeGrouping.days(from: entries, config: .default, calendar: utc, now: now)
        #expect(days.count == 2)
        #expect(days[0].date > days[1].date)                                   // newest day first
        #expect(days[0].episodes.count == 2)
        #expect(days[0].episodes[0].start > days[0].episodes[1].start)         // newest episode first
        #expect(days[0].episodes[0].entries.first!.capturedAt < days[0].episodes[0].entries.last!.capturedAt) // entries oldest first
    }

    @Test func aRunAcrossMidnightSplitsAtTheDayBoundary() {
        let entries = [
            entry(date(2026, 12, 23, 23, 58), app: "Terminal"),
            entry(date(2026, 12, 24, 0, 3), app: "Terminal"),   // only 5 min later
        ]
        let days = EpisodeGrouping.days(from: entries, config: .default, calendar: utc,
                                        now: date(2026, 12, 24, 12, 0))
        #expect(days.count == 2)
        #expect(days.allSatisfy { $0.episodes.count == 1 && $0.episodes[0].isStray })
    }

    // While older sightings exist, the oldest run may be cut: say so.
    @Test func theOldestRunIsPartialWhileOlderEntriesExist() {
        let entries = [
            entry(date(2026, 12, 24, 9, 0)), entry(date(2026, 12, 24, 9, 5)),
            entry(date(2026, 12, 24, 14, 0)), entry(date(2026, 12, 24, 14, 5)),
        ]
        let now = date(2026, 12, 24, 23, 0)
        let cut = EpisodeGrouping.days(from: entries, calendar: utc, now: now, hasOlder: true)[0].episodes
        #expect(cut.map(\.isPartial) == [false, true])
        #expect(cut[1].header == "…–09:05 · App · 2+ seen")
        let whole = EpisodeGrouping.days(from: entries, calendar: utc, now: now)[0].episodes
        #expect(whole.map(\.isPartial) == [false, false])
    }

    @Test func aCutLoneEntryIsNotCalledAStray() {
        let day = EpisodeGrouping.days(from: [entry(date(2026, 12, 24, 9, 0))], calendar: utc,
                                       now: date(2026, 12, 24, 23, 0), hasOlder: true)[0]
        #expect(!day.episodes[0].isStray)
    }

    // maxSpan cuts count from the run's start, so every piece of the run may move.
    @Test func everyPieceOfACutRunIsPartial() {
        let base = date(2026, 12, 24, 13, 0)
        let run = (0...25).map { entry(base.addingTimeInterval(Double($0) * 480)) }
        let later = entry(date(2026, 12, 24, 20, 0))
        let eps = EpisodeGrouping.days(from: run + [later], calendar: utc, now: later.capturedAt, hasOlder: true)[0].episodes
        #expect(eps.map(\.isPartial) == [false, true, true])
    }

    @Test func todayAndYesterdayGetDiaryHeadings() {
        let now = date(2026, 12, 24, 12, 0)
        let days = EpisodeGrouping.days(from: [
            entry(date(2026, 12, 24, 10, 0)),
            entry(date(2026, 12, 23, 10, 0)),
            entry(date(2026, 12, 20, 10, 0)),
        ], config: .default, calendar: utc, now: now)
        #expect(days[0].heading == "TODAY · 24 DECEMBER")
        #expect(days[1].heading == "YESTERDAY · 23 DECEMBER")
        #expect(days[2].heading == "SUNDAY · 20 DECEMBER")
    }
}

// Navigation over the derived order (↑↓ by entry, ⌥↑↓ by episode).

@MainActor
@Suite struct LedgerNavigationTests {

    private func loadedModel() async -> LedgerModel {
        // Two days, three episodes total; built so display order is well-defined.
        let entries = [
            entry(date(2026, 12, 24, 14, 0), app: "A"),   // today, afternoon episode
            entry(date(2026, 12, 24, 14, 5), app: "A"),
            entry(date(2026, 12, 24, 9, 0), app: "B"),    // today, morning episode
            entry(date(2026, 12, 24, 9, 4), app: "B"),
            entry(date(2026, 12, 23, 11, 0), app: "C"),   // yesterday, stray
        ]
        let model = LedgerModel(source: FakeSource(entries), calendar: utc)
        await model.load()
        return model
    }

    @Test func downArrowWalksEveryEntryTopToBottom() async {
        let model = await loadedModel()
        let order = model.displayOrder
        #expect(order.count == 5)
        #expect(model.selection == order.first)   // selects the top on load
        model.selectNextEntry()
        #expect(model.selection == order[1])
        // Walk to the end; it should not run off.
        for _ in 0..<10 { model.selectNextEntry() }
        #expect(model.selection == order.last)
    }

    @Test func optionArrowJumpsByEpisode() async {
        let model = await loadedModel()
        let anchors = model.episodeAnchors
        #expect(anchors.count == 3)
        #expect(model.selection == anchors[0])   // top entry is also the first episode anchor
        model.selectNextEpisode()
        #expect(model.selection == anchors[1])
        model.selectNextEpisode()
        #expect(model.selection == anchors[2])
        model.selectPreviousEpisode()
        #expect(model.selection == anchors[1])
    }

    @Test func optionDownFromMidEpisodeGoesToTheNextEpisode() async {
        let model = await loadedModel()
        let order = model.displayOrder
        model.selection = order[1]                // second row of the first episode
        model.selectNextEpisode()
        #expect(model.selection == model.episodeAnchors[1])
    }

    @Test func spaceTogglesTheReader() async {
        let model = await loadedModel()
        let open = model.readerOpen
        model.toggleReader()
        #expect(model.readerOpen == !open)
    }

    @Test func adjustingGapRerulesTheBook() async {
        // The 11-min pair: one episode at gap 10, merged at gap 12.
        let entries = [
            entry(date(2026, 12, 24, 10, 52), app: "Slack"),
            entry(date(2026, 12, 24, 11, 3), app: "Safari"),
        ]
        let model = LedgerModel(source: FakeSource(entries), calendar: utc)
        await model.load()
        #expect(model.episodeAnchors.count == 2)   // two strays at 10 min
        model.adjustGap(byMinutes: 2)              // 12 min
        #expect(model.gapMinutes == 12)
        #expect(model.episodeAnchors.count == 1)   // now one episode
    }
}

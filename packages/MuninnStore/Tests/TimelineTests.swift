import Testing
import Foundation
import MuninnCore
@testable import MuninnStore

// `ItemQueries.timeline`: the capture log, paged by event.

@Suite("Timeline pages")
struct TimelineTests {
    private let base = Date(timeIntervalSince1970: 1_700_000_000)

    /// Every event, by following cursors until `hasMore` is false.
    private func walk(_ db: Database, limit: Int) throws -> [TimelineEvent] {
        var all: [TimelineEvent] = []
        var cursor: TimelineCursor?
        while true {
            let page = try ItemQueries.timeline(db, before: cursor, limit: limit)
            all += page.events
            guard page.hasMore, let last = page.events.last else { return all }
            cursor = TimelineCursor(capturedAt: last.capturedAt, eventID: last.id)
        }
    }

    /// The 2026-12-26 review bug: reading "the newest N items" dropped the
    /// neighbours of an old copy when only that one was copied again.
    @Test func anItemCopiedAgainDoesNotHideItsOldNeighbours() async throws {
        let tmp = try TempDB()
        let store = try StoreWriter(path: tmp.path)
        for (minute, clip) in [(0, "a"), (1, "b"), (2, "c"), (900, "d"), (901, "a")] {
            _ = try await store.capture(text(clip, at: base.addingTimeInterval(Double(minute) * 60)))
        }
        let db = try Database(path: tmp.path, readOnly: true)
        for limit in 1...6 {
            #expect(try walk(db, limit: limit).map(\.item.preview) == ["a", "d", "c", "b", "a"], "limit \(limit)")
        }
    }

    @Test func eventsInTheSameMillisecondAreNeitherSkippedNorRepeated() async throws {
        let tmp = try TempDB()
        let store = try StoreWriter(path: tmp.path)
        for n in 0..<7 { _ = try await store.capture(text("clip \(n)", at: base)) }
        let db = try Database(path: tmp.path, readOnly: true)
        let ids = try walk(db, limit: 2).map(\.id)
        #expect(ids.count == 7)
        #expect(Set(ids).count == 7)
        #expect(ids == ids.sorted(by: >))
    }

    @Test func anEmptyStoreIsAnEmptyPage() async throws {
        let tmp = try TempDB()
        _ = try StoreWriter(path: tmp.path)
        let db = try Database(path: tmp.path, readOnly: true)
        #expect(try ItemQueries.timeline(db, limit: 10) == TimelinePage(events: [], hasMore: false))
    }
}

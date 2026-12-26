import Testing
import Foundation
import MuninnCore
@testable import MuninnStore

// The bounded-query ledger read (`ItemQueries.ledgerEvents`) that replaces the
// old N+1 loop. Each test builds its own temporary store; nothing touches real
// user data.

@Suite("Ledger read: bounded query")
struct LedgerReadTests {

    /// One row per capture event, with item facts (kind, pin, seen-count) joined
    /// on. Two captures of the same text are one item seen twice → two rows.
    @Test func flattensEveryCaptureEventWithItemFacts() async throws {
        let tmp = try TempDB()
        let store = try StoreWriter(path: tmp.path)
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        _ = try await store.capture(text("alpha", at: base, app: "Xcode"))
        _ = try await store.capture(text("beta", at: base.addingTimeInterval(60), app: "Safari"))
        _ = try await store.capture(text("alpha", at: base.addingTimeInterval(120), app: "Terminal")) // alpha again

        let db = try Database(path: tmp.path, readOnly: true)
        let rows = try ItemQueries.ledgerEvents(db, limit: 500)

        #expect(rows.count == 3) // three capture events across two items
        let alpha = rows.filter { $0.text == "alpha" }
        #expect(alpha.count == 2)              // the same clip, two sightings
        #expect(alpha.allSatisfy { $0.seenCount == 2 })
        #expect(Set(rows.map(\.appName)) == ["Xcode", "Safari", "Terminal"])
        #expect(rows.allSatisfy { $0.kind == .text })
        #expect(rows.allSatisfy { !$0.isPinned })
    }

    /// The whole read is a bounded number of statements — five per batch of
    /// items (id list once, then facts/text/urls/events per batch) — never one
    /// per item. Proven by counting statements with a small batch size.
    @Test func issuesABoundedNumberOfStatements() async throws {
        let tmp = try TempDB()
        let store = try StoreWriter(path: tmp.path)
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        for i in 0..<5 {
            _ = try await store.capture(text("clip \(i)", at: base.addingTimeInterval(Double(i)), app: "App\(i)"))
        }

        let db = try Database(path: tmp.path, readOnly: true)

        // 5 items, batch size 2 → ceil(5/2) = 3 batches → 1 + 4*3 = 13 statements,
        // independent of how many capture events each item has.
        var statements = 0
        let rows = try ItemQueries.ledgerEvents(db, limit: 500, batchSize: 2, onStatement: { statements += 1 })
        #expect(rows.count == 5)
        #expect(statements == 1 + 4 * 3)

        // One batch for the same data → the constant five statements.
        var single = 0
        _ = try ItemQueries.ledgerEvents(db, limit: 500, batchSize: 500, onStatement: { single += 1 })
        #expect(single == 1 + 4 * 1)
    }

    @Test func emptyStoreReadsNoRowsInOneStatement() async throws {
        let tmp = try TempDB()
        _ = try StoreWriter(path: tmp.path)
        let db = try Database(path: tmp.path, readOnly: true)

        var statements = 0
        let rows = try ItemQueries.ledgerEvents(db, limit: 500, batchSize: 500, onStatement: { statements += 1 })
        #expect(rows.isEmpty)
        #expect(statements == 1) // the id query alone; nothing to fetch
    }

    @Test func limitCapsTheItemsRead() async throws {
        let tmp = try TempDB()
        let store = try StoreWriter(path: tmp.path)
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        for i in 0..<4 {
            _ = try await store.capture(text("clip \(i)", at: base.addingTimeInterval(Double(i))))
        }
        let db = try Database(path: tmp.path, readOnly: true)
        let rows = try ItemQueries.ledgerEvents(db, limit: 2)
        #expect(rows.count == 2) // only the two most recently seen items
    }
}

import Foundation
import MuninnCore

/// One `capture_events` row flattened with just enough of its `content_items`
/// row to build a Keeper's Ledger entry. Store-level and ledger-agnostic: the
/// ledger library maps these to its own `LedgerEntry`, so `MuninnStore` stays
/// free of any ledger type.
public struct LedgerEventRow: Sendable, Equatable {
    public let eventID: Int64
    public let itemID: Int64
    public let capturedAt: Date
    public let appName: String?
    public let kind: ItemKind
    /// Full plain text of the item's primary text representation; nil for
    /// images, PDFs and bare file references.
    public let text: String?
    /// The item's first URL representation, when it has one.
    public let url: String?
    /// Byte size of the primary representation, when known.
    public let byteSize: Int64?
    public let isPinned: Bool
    /// `content_items.capture_count` — total sightings of this clip.
    public let seenCount: Int

    public init(
        eventID: Int64, itemID: Int64, capturedAt: Date, appName: String?, kind: ItemKind,
        text: String?, url: String?, byteSize: Int64?, isPinned: Bool, seenCount: Int
    ) {
        self.eventID = eventID
        self.itemID = itemID
        self.capturedAt = capturedAt
        self.appName = appName
        self.kind = kind
        self.text = text
        self.url = url
        self.byteSize = byteSize
        self.isPinned = isPinned
        self.seenCount = seenCount
    }
}

extension ItemQueries {
    /// Every sighting of the `limit` most-recently-seen items, flattened for the
    /// Keeper's Ledger, in a **bounded number of queries** — not one per item.
    ///
    /// The old ledger read ran `detail` + `history` per item (≈5 statements each,
    /// ~2500 for 500 items). This runs a constant five statements per batch of
    /// `batchSize` items: the id list once, then item facts, text, urls and
    /// capture events fetched with an `IN (…)` set. For the default 500-item,
    /// 500-batch read that is exactly five statements, independent of how many
    /// items or events the store holds. Order is unspecified; `EpisodeGrouping`
    /// sorts by time, so callers need not.
    public static func ledgerEvents(
        _ db: Database, limit: Int, batchSize: Int = 500
    ) throws -> [LedgerEventRow] {
        try ledgerEvents(db, limit: limit, batchSize: batchSize, onStatement: nil)
    }

    /// Testable core: `onStatement` fires once per SQL statement, so a test can
    /// assert the query count is bounded (see `LedgerReadTests`).
    static func ledgerEvents(
        _ db: Database, limit: Int, batchSize: Int, onStatement: (() -> Void)?
    ) throws -> [LedgerEventRow] {
        precondition(batchSize > 0)

        onStatement?()
        let ids = try db.query(
            "SELECT id FROM content_items ORDER BY last_captured_at DESC LIMIT ?",
            [.int(Int64(max(0, limit)))]) { $0.int(0) }
        guard !ids.isEmpty else { return [] }

        struct ItemFacts { let kind: ItemKind; let byteSize: Int64?; let isPinned: Bool; let seenCount: Int }
        struct RawEvent { let eventID: Int64; let itemID: Int64; let capturedAt: Date; let app: String? }
        var facts: [Int64: ItemFacts] = [:]
        var text: [Int64: String] = [:]
        var url: [Int64: String] = [:]
        var rawEvents: [RawEvent] = []

        var start = 0
        while start < ids.count {
            let batch = Array(ids[start..<min(start + batchSize, ids.count)])
            let marks = Array(repeating: "?", count: batch.count).joined(separator: ",")
            let args = batch.map(SQLValue.int)

            // 1. Item facts: kind, size, pin and seen-count for the whole batch.
            onStatement?()
            for row in try db.query("""
                SELECT ci.id, ci.primary_kind, ci.capture_count, ci.is_pinned,
                       (SELECT r.byte_size FROM representations r
                         WHERE r.content_item_id = ci.id AND r.role = 'primary' LIMIT 1)
                FROM content_items ci WHERE ci.id IN (\(marks))
                """, args, { row in
                    (row.int(0),
                     ItemFacts(
                        kind: ItemKind(rawValue: row.text(1) ?? "") ?? .other,
                        byteSize: row.optionalInt(4),
                        isPinned: row.int(3) != 0,
                        seenCount: Int(row.int(2))))
                }) {
                facts[row.0] = row.1
            }

            // 2. First plain-text representation per item.
            onStatement?()
            for (id, t) in try db.query("""
                SELECT content_item_id, text FROM representations
                WHERE content_item_id IN (\(marks)) AND text IS NOT NULL
                  AND uti IN (\(Schema.plainTextUTIList))
                ORDER BY content_item_id, id
                """, args, { ($0.int(0), $0.text(1)) }) {
                if text[id] == nil, let t { text[id] = t }
            }

            // 3. First URL representation per item.
            onStatement?()
            for (id, u) in try db.query("""
                SELECT content_item_id, url FROM representations
                WHERE content_item_id IN (\(marks)) AND url IS NOT NULL
                ORDER BY content_item_id, id
                """, args, { ($0.int(0), $0.text(1)) }) {
                if url[id] == nil, let u { url[id] = u }
            }

            // 4. Every capture event for the batch.
            onStatement?()
            for row in try db.query("""
                SELECT id, content_item_id, captured_at, source_app_name
                FROM capture_events WHERE content_item_id IN (\(marks))
                ORDER BY captured_at, id
                """, args, { ($0.int(0), $0.int(1), $0.int(2), $0.text(3)) }) {
                rawEvents.append(RawEvent(eventID: row.0, itemID: row.1, capturedAt: Timestamp.date(row.2), app: row.3))
            }

            start += batchSize
        }

        return rawEvents.compactMap { e in
            guard let f = facts[e.itemID] else { return nil }
            let u = url[e.itemID]
            let kind = f.kind
            return LedgerEventRow(
                eventID: e.eventID, itemID: e.itemID, capturedAt: e.capturedAt,
                appName: e.app, kind: kind, text: text[e.itemID], url: u,
                byteSize: f.byteSize, isPinned: f.isPinned, seenCount: f.seenCount)
        }
    }
}

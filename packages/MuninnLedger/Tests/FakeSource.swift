import Foundation
import MuninnCore
@testable import MuninnLedger

/// A paged source whose log the test edits, and which can be made to fail.
actor FakeSource: LedgerSource {
    private var log: [LedgerEntry]
    private var error: LedgerSourceError?
    private(set) var fullTextReads = 0
    private(set) var pageReads = 0

    init(_ log: [LedgerEntry] = [], error: LedgerSourceError? = nil) {
        self.log = log
        self.error = error
    }

    func add(_ entries: [LedgerEntry]) { log += entries }
    func remove(_ id: Int64) { log.removeAll { $0.id == id } }
    func fail(_ error: LedgerSourceError?) { self.error = error }

    func page(before: TimelineCursor?, limit: Int) throws -> LedgerPage {
        pageReads += 1
        if let error { throw error }
        let older = log
            .sorted { ($0.capturedAt, $0.id) > ($1.capturedAt, $1.id) }
            .filter { entry in before.map { (entry.capturedAt, entry.id) < ($0.capturedAt, $0.eventID) } ?? true }
        let cut = older.prefix(limit).map {
            $0.with(text: $0.text.map { String($0.prefix(MuninnLimits.previewCharacters)) })
        }
        return LedgerPage(entries: Array(cut), hasMore: older.count > limit)
    }

    func fullText(itemID: Int64) throws -> String? {
        if let error { throw error }
        fullTextReads += 1
        guard let entry = log.first(where: { $0.itemID == itemID }) else { throw LedgerSourceError.itemGone }
        return entry.text
    }
}

/// `count` sightings, one a minute, ids 1 (oldest) to `count`.
func minuteLog(_ count: Int, from start: Date = Date(timeIntervalSince1970: 1_700_006_400)) -> [LedgerEntry] {
    (1...count).map {
        LedgerEntry(id: Int64($0), itemID: Int64($0), capturedAt: start.addingTimeInterval(Double($0) * 60),
                    app: "App", kind: .text, text: "clip \($0)")
    }
}

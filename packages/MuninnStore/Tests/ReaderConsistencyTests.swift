import Testing
import Foundation
import MuninnCore
@testable import MuninnStore

/// `doctor`'s quick_check on a long-lived reader must stay "ok" after every
/// kind of write (found in the gate U end-to-end run: it reported an FTS5
/// checksum mismatch until the helper restarted), and that reader's searches
/// must see the writer's latest index.
@Suite("v2 store: long-lived readers")
struct ReaderConsistencyTests {
    func quickCheck(_ reader: StoreReader) async throws -> [String] {
        try await reader.read { try ItemQueries.quickCheck($0) }
    }

    @Test func readerStaysConsistentAcrossWrites() async throws {
        let tmp = try TempDB()
        let store = try StoreWriter(path: tmp.path)
        let reader = try StoreReader(path: tmp.path)
        var steps: [(String, [String])] = []

        let a = try await store.capture(text("alpha text one"))
        steps.append(("capture", try await quickCheck(reader)))
        _ = try await store.capture(capture([RepresentationInput(uti: rtfUTI, role: .primary, payload: .data(Data("{\\rtf1 x}".utf8)))]))
        _ = try await store.capture(text("beta"))
        steps.append(("captures", try await quickCheck(reader)))
        _ = try await store.recordSelfCopy(itemID: a.itemID, at: Date(), changeCount: nil)
        steps.append(("self-copy", try await quickCheck(reader)))
        _ = try await store.setPinned(a.itemID, true)
        steps.append(("pin", try await quickCheck(reader)))
        _ = try await store.setPinned(a.itemID, false)
        steps.append(("unpin", try await quickCheck(reader)))
        _ = try await store.delete(a.itemID)
        steps.append(("delete", try await quickCheck(reader)))

        let hits = try await reader.read {
            try $0.query("SELECT rowid FROM search_index WHERE search_index MATCH '\"beta\"'") { $0.int(0) }
        }
        #expect(hits.count == 1)

        for (step, result) in steps {
            #expect(result == ["ok"], "after \(step): \(result)")
        }
    }
}

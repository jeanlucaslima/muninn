import Testing
import Foundation
import MuninnCore
import MuninnStore
import MuninnLedger
@testable import MuninnLedgerStore

// The debug tool's source: a copy of a store is read read-only, and the live
// data directories are refused. Each test uses its own temp store.

private final class TempStore {
    let directory: URL
    var path: String { directory.appendingPathComponent("muninn.db").path }
    init() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ledger-store-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }
    deinit { try? FileManager.default.removeItem(at: directory) }
}

@Suite struct StoreLedgerSourceTests {

    @Test func readsEntriesFromACopyReadOnly() async throws {
        let tmp = try TempStore()
        let store = try StoreWriter(path: tmp.path)
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        _ = try await store.capture(CaptureInput(
            capturedAt: base,
            source: SourceApp(bundleID: "com.apple.dt.Xcode", name: "Xcode", confidence: .high),
            changeCount: nil, availableTypes: ["public.utf8-plain-text"],
            representations: [RepresentationInput(uti: "public.utf8-plain-text", role: .primary, payload: .text("hello"))]))

        let source = try StoreLedgerSource(path: tmp.path)
        let entries = try await source.page(before: nil, limit: 50).entries
        #expect(entries.count == 1)
        #expect(entries.first?.text == "hello")
        #expect(entries.first?.app == "Xcode")
        let id = try #require(entries.first?.itemID)
        #expect(try await source.fullText(itemID: id) == "hello")

        _ = try await store.setProtected(id, true)
        await #expect(throws: LedgerSourceError.itemGone) { try await source.fullText(itemID: id) }
    }

    @Test func refusesTheLiveDataDirectory() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let live = "\(home)/Library/Application Support/Muninn/muninn.db"
        #expect(throws: StoreLedgerSource.Refusal.self) {
            _ = try StoreLedgerSource(path: live)
        }
    }

    @Test func emptyStoreReadsNoEntriesNeverSynthetic() async throws {
        let tmp = try TempStore()
        _ = try StoreWriter(path: tmp.path)
        let source = try StoreLedgerSource(path: tmp.path)
        let entries = try await source.page(before: nil, limit: 50).entries
        #expect(entries.isEmpty)   // explicit empty; the model renders an empty state
    }
}

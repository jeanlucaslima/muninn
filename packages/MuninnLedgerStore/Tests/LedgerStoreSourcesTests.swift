import Testing
import Foundation
import MuninnCore
import MuninnStore
import MuninnLedger
@testable import MuninnLedgerStore

// The store-backed sources: a real read-only store maps to ledger entries
// through the bounded-query read, the live data directories are refused, and no
// path ever falls back to synthetic data. Each test uses its own temp store.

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
        let entries = try await source.load()
        #expect(entries.count == 1)
        #expect(entries.first?.text == "hello")
        #expect(entries.first?.app == "Xcode")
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
        let entries = try await source.load()
        #expect(entries.isEmpty)   // explicit empty; the model renders an empty state
    }
}

@Suite struct LedgerEntryMappingTests {

    @Test func fileRowDerivesItsNameFromTheURL() {
        let row = LedgerEventRow(
            eventID: 1, itemID: 1, capturedAt: Date(), appName: "Finder", kind: .file,
            text: nil, url: "file:///Users/x/invoice-2026.pdf", byteSize: 1024, isPinned: false, seenCount: 1)
        let entry = ledgerEntry(from: row)
        #expect(entry.fileName == "invoice-2026.pdf")
        #expect(entry.kind == .file)
    }

    @Test func textRowCarriesTextAndSeenCount() {
        let row = LedgerEventRow(
            eventID: 2, itemID: 2, capturedAt: Date(), appName: "Notes", kind: .text,
            text: "note body", url: nil, byteSize: nil, isPinned: true, seenCount: 4)
        let entry = ledgerEntry(from: row)
        #expect(entry.text == "note body")
        #expect(entry.fileName == nil)
        #expect(entry.isPinned)
        #expect(entry.seenCount == 4)
    }
}

@Suite struct UserDefaultsGapStoreTests {

    @Test func roundTripsThroughUserDefaults() {
        let suite = "ledger-gap-test-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = UserDefaultsGapStore(suiteName: suite)

        #expect(store.loadGap() == nil)         // nothing saved yet
        store.saveGap(TimeInterval(14 * 60))
        #expect(store.loadGap() == TimeInterval(14 * 60))
    }
}

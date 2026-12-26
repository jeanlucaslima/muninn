import Testing
import Foundation
import MuninnCore
@testable import MuninnLedger

// The Ledger's view-state behaviours added for daily use: honest load states,
// persisted/re-ruling episode gap, the recording-eye mapping, the reader's
// no-echo title, and the window command map. All pure — no window, no store.

private func entry(_ secondsFromNow: Double, text: String? = "x", app: String? = "App") -> LedgerEntry {
    let at = Date().addingTimeInterval(secondsFromNow)
    let id = Int64(bitPattern: UInt64(abs(secondsFromNow.hashValue)))
    return LedgerEntry(id: id, itemID: id, capturedAt: at, app: app, kind: .text, text: text)
}

/// A source that returns fixed entries, empties, or throws — to drive load state.
private struct StubSource: LedgerSource {
    enum Mode { case entries([LedgerEntry]), empty, fail(String) }
    let mode: Mode
    struct Boom: Error, CustomStringConvertible { let message: String; var description: String { message } }
    func load() async throws -> [LedgerEntry] {
        switch mode {
        case .entries(let e): return e
        case .empty: return []
        case .fail(let m): throw Boom(message: m)
        }
    }
}

@MainActor
@Suite struct LedgerLoadStateTests {

    @Test func loadedWhenEntriesComeBack() async {
        let model = LedgerModel(source: StubSource(mode: .entries([entry(-60), entry(-30)])))
        await model.load()
        #expect(model.loadState == .loaded)
        #expect(!model.days.isEmpty)
        #expect(model.selection != nil)
    }

    @Test func emptyStoreIsAnExplicitEmptyState() async {
        let model = LedgerModel(source: StubSource(mode: .empty))
        await model.load()
        #expect(model.loadState == .empty)   // never synthetic
        #expect(model.days.isEmpty)
    }

    @Test func aThrownErrorSurfacesWithItsMessage() async {
        let model = LedgerModel(source: StubSource(mode: .fail("disk is on fire")))
        await model.load()
        #expect(model.loadState == .failed("disk is on fire"))
        #expect(model.days.isEmpty)          // never synthetic
    }
}

@MainActor
@Suite struct LedgerGapTests {

    @Test func aSavedGapLoadsOnInit() {
        let store = InMemoryGapStore(TimeInterval(15 * 60))
        let model = LedgerModel(source: StubSource(mode: .empty), gapStore: store)
        #expect(model.gapMinutes == 15)      // the saved value, not the default 10
    }

    @Test func settingTheGapPersistsAndReRules() async {
        let store = InMemoryGapStore()
        // Two clips 11 min apart: one episode at 12 min, two strays at 10.
        let base = Date()
        let a = LedgerEntry(id: 1, itemID: 1, capturedAt: base, app: "A", kind: .text, text: "a")
        let b = LedgerEntry(id: 2, itemID: 2, capturedAt: base.addingTimeInterval(11 * 60), app: "B", kind: .text, text: "b")
        let model = LedgerModel(source: StubSource(mode: .entries([a, b])), gapStore: store)
        await model.load()

        model.setGap(minutes: 12)
        #expect(store.loadGap() == TimeInterval(12 * 60))      // persisted
        let merged = model.days.flatMap(\.episodes).filter { !$0.isStray }
        #expect(merged.count == 1)                             // re-ruled into one episode

        model.setGap(minutes: 10)
        #expect(model.days.flatMap(\.episodes).allSatisfy { $0.isStray })  // split again
    }

    @Test func theGapIsClampedToItsRange() async {
        let model = LedgerModel(source: StubSource(mode: .empty))
        await model.load()
        model.setGap(minutes: 999)
        #expect(model.gapMinutes == EpisodeGapLimits.maxMinutes)
        model.setGap(minutes: 0)
        #expect(model.gapMinutes == EpisodeGapLimits.minMinutes)
    }
}

@MainActor
@Suite struct LedgerRecordingTests {

    @Test func mirrorsTheInjectedStatus() async {
        let model = LedgerModel(
            source: StubSource(mode: .empty),
            statusProvider: FixedRecordingStatus(.paused))
        // One poll tick, then stop.
        let task = Task { await model.pollRecording(interval: .milliseconds(10)) }
        try? await Task.sleep(for: .milliseconds(30))
        task.cancel()
        #expect(model.recording == .paused)
    }

    @Test func noProviderWithASyntheticBannerReportsSynthetic() async {
        let model = LedgerModel(source: StubSource(mode: .empty), banner: "Synthetic data")
        await model.pollRecording(interval: .milliseconds(10))
        #expect(model.recording == .synthetic)
    }
}

@Suite struct ReaderTitleTests {

    @Test func shortTextDoesNotRepeatAsTitleAndBody() {
        let e = LedgerEntry(id: 1, itemID: 1, capturedAt: Date(), app: "A", kind: .text, text: "hello world")
        #expect(e.readerTitle(kind: .text) == nil)   // body shows it; no echoed title
    }

    @Test func linkKeepsItsHostAsTitle() {
        let e = LedgerEntry(id: 1, itemID: 1, capturedAt: Date(), app: "A", kind: .text,
                            url: "https://example.com/a/b")
        #expect(e.readerTitle(kind: .link) == "example.com")
    }

    @Test func fileKeepsItsName() {
        let e = LedgerEntry(id: 1, itemID: 1, capturedAt: Date(), app: "A", kind: .file, fileName: "invoice.pdf")
        #expect(e.readerTitle(kind: .file) == "invoice.pdf")
    }
}

@Suite struct LedgerCommandTests {

    @Test func commandQClosesAndNeverQuits() {
        #expect(LedgerCommand.forKey(chars: "q", command: true, option: false, shift: false, control: false) == .closeWindow)
    }

    @Test func optionCommandQQuits() {
        #expect(LedgerCommand.forKey(chars: "q", command: true, option: true, shift: false, control: false) == .quitApp)
    }

    @Test func commandWCloses() {
        #expect(LedgerCommand.forKey(chars: "w", command: true, option: false, shift: false, control: false) == .closeWindow)
    }

    @Test func commandCommaOpensSettings() {
        #expect(LedgerCommand.forKey(chars: ",", command: true, option: false, shift: false, control: false) == .settings)
    }

    @Test func commandRReloads() {
        #expect(LedgerCommand.forKey(chars: "r", command: true, option: false, shift: false, control: false) == .reload)
    }

    @Test func plainKeysAreNotCommands() {
        #expect(LedgerCommand.forKey(chars: "q", command: false, option: false, shift: false, control: false) == .none)
        #expect(LedgerCommand.forKey(chars: "x", command: true, option: false, shift: false, control: false) == .none)
    }
}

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

@MainActor
@Suite struct LedgerLoadStateTests {

    @Test func loadedWhenEntriesComeBack() async {
        let model = LedgerModel(source: FakeSource([entry(-60), entry(-30)]))
        await model.load()
        #expect(model.loadState == .loaded)
        #expect(!model.days.isEmpty)
        #expect(model.selection != nil)
    }

    @Test func emptyStoreIsAnExplicitEmptyState() async {
        let model = LedgerModel(source: FakeSource())
        await model.load()
        #expect(model.loadState == .empty)   // never synthetic
        #expect(model.days.isEmpty)
    }

    @Test func aThrownErrorSurfacesWithItsMessage() async {
        let model = LedgerModel(source: FakeSource(error: .failed("disk is on fire")))
        await model.load()
        #expect(model.loadState == .failed("disk is on fire"))
        #expect(model.days.isEmpty)          // never synthetic
    }

    @Test func aSilentHelperIsNotAnEmptyLedger() async {
        let model = LedgerModel(source: FakeSource(error: .helperUnavailable))
        await model.load()
        #expect(model.loadState == .unavailable)
    }
}

@MainActor
@Suite struct LedgerPagingTests {

    @Test func olderEntriesLoadUntilTheLogEnds() async {
        let log = minuteLog(450)
        let model = LedgerModel(source: FakeSource(log))
        await model.load()
        #expect(model.loadedCount == 200)
        #expect(model.hasOlder)
        #expect(model.days.last?.episodes.last?.isPartial == true)

        await model.loadOlder()
        await model.loadOlder()
        #expect(!model.hasOlder)
        #expect(Set(model.displayOrder) == Set(log.map(\.id)))
        #expect(model.loadedCount == 450)
        #expect(model.days.flatMap(\.episodes).allSatisfy { !$0.isPartial })
        await model.loadOlder()
        #expect(model.loadedCount == 450)
    }

    @Test func twoRequestsAtOnceLoadOnePage() async {
        let model = LedgerModel(source: FakeSource(minuteLog(700)))
        await model.load()
        async let a: Void = model.loadOlder()
        async let b: Void = model.loadOlder()
        _ = await (a, b)
        #expect(model.loadedCount == 400)
    }

    @Test func aFailedOlderPageSaysSoAndCanBeRetried() async {
        let source = FakeSource(minuteLog(300))
        let model = LedgerModel(source: source)
        await model.load()
        await source.fail(.helperUnavailable)
        await model.loadOlder()
        #expect(model.olderError != nil)
        #expect(model.hasOlder)
        #expect(model.loadedCount == 200)
        await source.fail(nil)
        await model.loadOlder()
        #expect(model.olderError == nil)
        #expect(model.loadedCount == 300)
    }
}

@MainActor
@Suite struct LedgerReaderTests {
    private func model(text: String) async -> (LedgerModel, FakeSource) {
        let source = FakeSource([LedgerEntry(id: 1, itemID: 1, capturedAt: Date(), app: "A", kind: .text, text: text)])
        let model = LedgerModel(source: source)
        await model.load()
        return (model, source)
    }

    @Test func aLongClipIsReadWhole() async {
        let text = String(repeating: "word ", count: 500)
        let (model, _) = await model(text: text)
        #expect(model.selectedEntry?.text?.count == 200)
        #expect(model.readerEntry == nil)        // being read, not passed off as whole
        await model.readSelection()
        #expect(model.readerEntry?.text == text)
    }

    @Test func aShortClipNeedsNoSecondRead() async {
        let (model, source) = await model(text: "short")
        await model.readSelection()
        #expect(model.readerEntry?.text == "short")
        #expect(await source.fullTextReads == 0)
    }

    @Test func aFailedReadSaysSo() async {
        let (model, source) = await model(text: String(repeating: "x", count: 500))
        await source.fail(.helperUnavailable)
        await model.readSelection()
        #expect(model.readingError != nil)
        #expect(model.readerEntry?.text?.count == 200)
    }
}

@MainActor
@Suite struct LedgerGapTests {

    @Test func aSavedGapLoadsOnInit() {
        let store = InMemoryGapStore(TimeInterval(15 * 60))
        let model = LedgerModel(source: FakeSource(), gapStore: store)
        #expect(model.gapMinutes == 15)      // the saved value, not the default 10
    }

    @Test func anOverrideWinsAndLeavesTheSavedGapAlone() async {
        let store = InMemoryGapStore(TimeInterval(15 * 60))
        let model = LedgerModel(source: FakeSource(), gapStore: store, gapOverride: TimeInterval(12 * 60))
        await model.load()
        #expect(model.gapMinutes == 12)
        #expect(store.loadGap() == TimeInterval(15 * 60))
        #expect(LedgerModel(source: FakeSource(), gapStore: store).gapMinutes == 15)
    }

    @Test func settingTheGapPersistsAndReRules() async {
        let store = InMemoryGapStore()
        // Two clips 11 min apart: one episode at 12 min, two strays at 10.
        let base = Date()
        let a = LedgerEntry(id: 1, itemID: 1, capturedAt: base, app: "A", kind: .text, text: "a")
        let b = LedgerEntry(id: 2, itemID: 2, capturedAt: base.addingTimeInterval(11 * 60), app: "B", kind: .text, text: "b")
        let model = LedgerModel(source: FakeSource([a, b]), gapStore: store)
        await model.load()

        model.setGap(minutes: 12)
        #expect(store.loadGap() == TimeInterval(12 * 60))      // persisted
        let merged = model.days.flatMap(\.episodes).filter { !$0.isStray }
        #expect(merged.count == 1)                             // re-ruled into one episode

        model.setGap(minutes: 10)
        #expect(model.days.flatMap(\.episodes).allSatisfy { $0.isStray })  // split again
    }

    @Test func theGapIsClampedToItsRange() async {
        let model = LedgerModel(source: FakeSource())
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
            source: FakeSource(),
            statusProvider: FixedRecordingStatus(.paused))
        // One poll tick, then stop.
        let task = Task { await model.pollRecording(interval: .milliseconds(10)) }
        try? await Task.sleep(for: .milliseconds(30))
        task.cancel()
        #expect(model.recording == .paused)
    }

    @Test func noProviderWithASyntheticBannerReportsSynthetic() async {
        let model = LedgerModel(source: FakeSource(), banner: "Synthetic data")
        await model.pollRecording(interval: .milliseconds(10))
        #expect(model.recording == .synthetic)
    }
}

@Suite struct TimelineEventMappingTests {
    private func event(_ kind: ItemKind, preview: String?) -> TimelineEvent {
        TimelineEvent(id: 9, capturedAt: Date(), sourceAppName: "Then", item: ItemSummary(
            id: 1, kind: kind, preview: preview, byteSize: 10, firstCapturedAt: Date(), lastCapturedAt: Date(),
            captureCount: 3, isPinned: true, isProtected: false, sourceBundleID: nil, sourceAppName: "Now"))
    }

    @Test func aFileRowShowsItsName() {
        let entry = LedgerEntry(event(.file, preview: "my invoice.pdf"))
        #expect(entry.preview == "my invoice.pdf")
        #expect(entry.fileName == "my invoice.pdf")
        #expect(entry.text == nil)
    }

    @Test func aFileNameWinsOverItsURL() {
        let file = SyntheticLedgerSource.entries.first { $0.kind == .file }
        #expect(file?.url != nil)
        #expect(file?.preview == "invoice-2026-11.pdf")
    }

    @Test func aTextRowKeepsTheEventsApp() {
        let entry = LedgerEntry(event(.text, preview: "hello"))
        #expect(entry.id == 9)
        #expect(entry.itemID == 1)
        #expect(entry.app == "Then")
        #expect(entry.text == "hello")
        #expect(entry.isPinned)
        #expect(entry.seenCount == 3)
    }
}

@MainActor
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

    @Test func optionCommandQDoesNothing() {
        #expect(LedgerCommand.forKey(chars: "q", command: true, option: true, shift: false, control: false) == .none)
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
